import { Inject, Injectable } from '@nestjs/common';
import { ApiError } from '../../common/api-error';
import type { AppConfig } from '../../config';
import { APP_CONFIG } from '../../database/database.service';
import { uuid } from '../../learning/learning-input';
import { AiService } from '../ai.service';
import { PERSONAS } from './personas';
import { createInput, messageInput, pageInput, scenarioGenerationInput } from './roleplay.input';
import { reportPrompt, turnPrompt } from './roleplay.prompts';
import { customReportPrompt, customTurnPrompt, scenarioPrompt } from './scenario.prompts';
import { scenarioSchema } from './scenario.schema';
import { RoleplayRepository } from './roleplay.repository';
import { reportSchema, turnSchema } from './roleplay.schema';
import { AiReport, Correction, Message, Report, RoleplayScenario, Session, TargetWord } from './roleplay.types';
import { occurrences } from './vocabulary-usage';

export const MAX_EXCHANGES = 30;
/** Model context for one turn: the newest messages, well above 10 exchanges. */
const CONTEXT_MESSAGES = 24;
const CONTEXT_CHARS = 16000;

interface Turn { message: string; correction: Correction | null; suggest_end: boolean }

const conflict = () => new ApiError(409, 'SESSION_CONFLICT', 'The session changed; reload it and retry');
const squash = (value: string) => value.normalize('NFC').toLowerCase().replace(/[’]/g, "'").replace(/\s+/g, ' ').trim();
const quoted = (original: string, sources: string[]) => squash(original) !== '' && sources.some(s => squash(s).includes(squash(original)));

export function contextWindow(messages: Message[]) {
  const window: { role: string; message: string }[] = [];
  let size = 0;
  for (let i = messages.length - 1; i >= 0 && window.length < CONTEXT_MESSAGES; i--) {
    size += messages[i]!.message.length;
    if (size > CONTEXT_CHARS && window.length) break;
    window.unshift({ role: messages[i]!.role, message: messages[i]!.message });
  }
  return window;
}

export function usage(targets: TargetWord[], messages: Message[]) {
  const learner = messages.filter(m => m.role === 'user');
  return targets.map(target => {
    const counts = learner.map(m => occurrences(target.word, m.message));
    const first = counts.findIndex(count => count > 0);
    return { ...target, used_count: counts.reduce((a, b) => a + b, 0), first_used_turn: first < 0 ? null : first + 1 };
  });
}

@Injectable()
export class RoleplayService {
  constructor(
    @Inject(APP_CONFIG) private readonly config: AppConfig,
    private readonly ai: AiService,
    private readonly sessions: RoleplayRepository,
  ) {}

  personas() {
    return Object.entries(PERSONAS).map(([id, p]) => ({ id, title: p.title, situation: p.situation, learner_role: p.learner_role }));
  }

  async generateScenario(user: string, body: unknown): Promise<RoleplayScenario> {
    const input = scenarioGenerationInput(body);
    return this.ai.structured<RoleplayScenario>(user, {
      feature: 'roleplay',
      thinking: 'minimal',
      systemInstruction: scenarioPrompt,
      schema: scenarioSchema,
      maxOutputTokens: 2048,
      data: input,
      check: value => Object.values(value).every(item => typeof item === 'string' ? item.trim().length > 0 : Array.isArray(item) && item.every(point => typeof point === 'string' && point.trim().length > 0)),
    });
  }

  async create(user: string, body: unknown) {
    const input = createInput(body);
    const idle = this.settings().roleplayIdleMinutes;
    const targets = await this.sessions.targetWords(user, input.cardIds, input.deckId);
    const opening = await this.turn(user, input.persona, input.scenario, input.level, [], null, targets);
    const messages: Message[] = [{ role: 'assistant', ...opening, correction: null, suggest_end: false, at: new Date().toISOString() }];
    return this.view(await this.sessions.create(user, input.persona, input.scenario, input.level, targets, messages, idle));
  }

  async list(user: string, query: unknown) {
    const { limit, offset } = pageInput(query);
    const { items, has_more } = await this.sessions.list(user, limit, offset);
    // Summaries only: transcripts are fetched one session at a time.
    return {
      items: items.map(session => { const { messages: _m, report: _r, ...summary } = this.view(session); return summary; }),
      pagination: { limit, offset, has_more },
    };
  }

  async get(user: string, id: string) {
    return this.view(await this.sessions.get(user, uuid(id)));
  }

  async delete(user: string, id: string) {
    await this.sessions.delete(user, uuid(id));
    return { deleted: true };
  }

  async send(user: string, id: string, body: unknown) {
    const input = messageInput(body);
    const idle = this.settings().roleplayIdleMinutes;
    const session = await this.sessions.get(user, uuid(id));
    // A retry of an already stored message gets the stored answer, at no cost.
    if (input.client_message_id) {
      const at = session.messages.findIndex(m => m.role === 'user' && m.client_message_id === input.client_message_id);
      if (at >= 0) {
        if (session.messages[at]!.message !== input.message) throw new ApiError(409, 'CONFLICT', 'client_message_id was used for another message');
        return this.view(session, session.messages[at + 1]);
      }
    }
    if (session.status !== 'active') throw new ApiError(409, 'SESSION_COMPLETED', 'This session has ended');
    if (session.expired) throw new ApiError(410, 'SESSION_EXPIRED', 'This session expired; end it for feedback or start a new one');
    if (session.messages.filter(m => m.role === 'user').length >= MAX_EXCHANGES) {
      throw new ApiError(409, 'SESSION_LIMIT_REACHED', 'Message limit reached; end the session for feedback');
    }
    const reply = await this.turn(user, session.persona, session.scenario_details, session.level, session.messages, input.message, session.target_words);
    const now = new Date().toISOString();
    const assistant: Message = { role: 'assistant', ...reply, at: now };
    const messages: Message[] = [...session.messages,
      { role: 'user', message: input.message, client_message_id: input.client_message_id, at: now }, assistant];
    const saved = await this.sessions.append(user, session.id, session.version, messages, idle);
    if (!saved) throw conflict();
    return this.view(saved, assistant);
  }

  async end(user: string, id: string) {
    const session = await this.sessions.get(user, uuid(id));
    if (session.status === 'completed') return this.view(session);
    const learner = session.messages.filter(m => m.role === 'user').map(m => m.message);
    let report: Report | null = null;
    if (learner.length) {
      const result = await this.ai.structured<AiReport>(user, {
        feature: 'roleplay', thinking: 'minimal', systemInstruction: session.scenario_details ? customReportPrompt : reportPrompt(session.persona as keyof typeof PERSONAS), schema: reportSchema, maxOutputTokens: 512,
        data: {
          scenario: session.scenario_details,
          level: session.level,
          // Partner lines are shortened: only the learner's own words are assessed.
          transcript: session.messages.map(m => ({ role: m.role, message: m.role === 'user' ? m.message : m.message.slice(0, 300) })),
        },
      });
      report = {
        ...result,
        // Quotes the learner never wrote are dropped rather than shown.
        grammar_mistakes: result.grammar_mistakes.filter(item => quoted(item.original, learner)),
        natural_alternatives: result.natural_alternatives.filter(item => quoted(item.original, learner)),
        pronunciation: { assessed: false, reason: 'Text-only session: no audio was analysed.' },
      };
    }
    const saved = await this.sessions.complete(user, session.id, session.version, report);
    if (saved) return this.view(saved);
    // A concurrent end won: return its result. A concurrent message: ask to retry.
    const current = await this.sessions.get(user, session.id);
    if (current.status === 'completed') return this.view(current);
    throw conflict();
  }

  private async turn(user: string, persona: Session['persona'], scenario: RoleplayScenario | null, level: Session['level'], history: Message[], learnerMessage: string | null, targets: TargetWord[]) {
    const current: Message[] = learnerMessage ? [...history, { role: 'user', message: learnerMessage, client_message_id: null, at: '' }] : history;
    const result = await this.ai.structured<Turn>(user, {
      feature: 'roleplay', thinking: 'minimal', systemInstruction: scenario ? customTurnPrompt : turnPrompt(persona as keyof typeof PERSONAS), schema: turnSchema, maxOutputTokens: 1024,
      data: {
        scenario,
        level, history: contextWindow(history), learner_message: learnerMessage,
        practice_words: usage(targets, current).filter(t => !t.used_count).map(t => t.word),
      },
      check: value => value.message.trim() !== '',
    });
    const correction = result.correction && learnerMessage && quoted(result.correction.original, [learnerMessage]) ? result.correction : null;
    return { message: result.message, correction, suggest_end: result.suggest_end };
  }

  private settings() {
    if (!this.config.ai) throw new ApiError(503, 'AI_UNAVAILABLE', 'AI is not available');
    return this.config.ai;
  }

  private view(session: Session, reply?: Message) {
    const exchanges = session.messages.filter(m => m.role === 'user').length;
    return {
      session_id: session.id, persona: session.persona, level: session.level,
      scenario: session.scenario_details,
      status: session.expired ? 'expired' as const : session.status,
      exchanges, max_exchanges: MAX_EXCHANGES,
      vocabulary: usage(session.target_words, session.messages),
      created_at: session.created_at, updated_at: session.updated_at, expires_at: session.expires_at,
      ...(reply ? { reply } : {}),
      messages: session.messages, report: session.report,
    };
  }
}
