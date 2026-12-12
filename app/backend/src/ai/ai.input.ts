import { randomUUID } from 'node:crypto';
import { invalid, object, uuid } from '../learning/learning-input';

export const LEVELS = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'] as const;
export type Level = typeof LEVELS[number] | null;

/** Scenarios and roles are server-owned so clients cannot define the AI's role. */
export const SCENARIOS = {
  cafe: { situation: 'Ordering at a café', learner_role: 'customer', ai_role: 'café server' },
  job_interview: { situation: 'Job interview', learner_role: 'candidate', ai_role: 'interviewer' },
  directions: { situation: 'Asking for directions', learner_role: 'a person looking for the way', ai_role: 'local resident' },
} as const;
export type Scenario = keyof typeof SCENARIOS;

export const MAX_MESSAGE = 1000;
export const MAX_HISTORY = 40; // 20 exchanges; the specification requires at least 10.
export const MAX_HISTORY_CHARS = 12000;

function body(value: unknown, allowed: string[]): Record<string, unknown> {
  const input = object(value);
  if (Object.keys(input).some(key => !allowed.includes(key))) throw invalid('Unknown or server-owned fields');
  return input;
}
function text(value: unknown, max: number): string {
  if (typeof value !== 'string') throw invalid('Expected text');
  // Drop control and invisible formatting characters that can hide instructions.
  const result = value.normalize('NFC').replace(/(?![\n\t])[\p{Cc}\p{Cf}]/gu, '').trim();
  if (!result || result.length > max) throw invalid(`Text must contain 1 to ${max} characters`);
  return result;
}
export const message = (value: unknown) => text(value, MAX_MESSAGE);
const optionalText = (value: unknown, max: number) => value === undefined || value === null ? null : text(value, max);
export function level(value: unknown): Level {
  if (value === undefined || value === null) return null;
  if (!LEVELS.includes(value as typeof LEVELS[number])) throw invalid('Level must be A1 to C2');
  return value as Level;
}

export function explanationInput(value: unknown) {
  const input = body(value, ['word', 'level', 'language']);
  const language = input.language ?? 'vi';
  if (language !== 'vi' && language !== 'en') throw invalid('Language must be vi or en');
  return { word: text(input.word, 100).replace(/\s+/g, ' '), level: level(input.level), language };
}

export const EXAMPLE_TONES = ['formal', 'informal', 'professional', 'colloquial'] as const;
export type ExampleTone = typeof EXAMPLE_TONES[number] | 'neutral';

export function examplesInput(value: unknown) {
  const input = body(value, ['word', 'level', 'meaning', 'topic', 'tone']);
  const tone = input.tone ?? 'neutral';

  if (tone !== 'neutral' && !EXAMPLE_TONES.includes(tone as typeof EXAMPLE_TONES[number])) {
    throw invalid('Tone must be formal, informal, professional or colloquial');
  }

  return {
    word: text(input.word, 100),
    level: level(input.level),
    meaning: optionalText(input.meaning, 500),
    topic: optionalText(input.topic, 200),
    tone: tone as ExampleTone,
  };
}

export interface Turn { role: 'user' | 'assistant'; message: string }

export function roleplayInput(value: unknown) {
  const input = body(value, ['session_id', 'scenario', 'level', 'history', 'message', 'end']);
  if (typeof input.scenario !== 'string' || !Object.hasOwn(SCENARIOS, input.scenario)) throw invalid('Unknown scenario');
  const end = input.end ?? false;
  if (typeof end !== 'boolean') throw invalid('end must be a boolean');
  const message = optionalText(input.message, MAX_MESSAGE);
  // Ending without a new message gets room for one more exchange, so a session
  // that reached the limit can still be assessed.
  const closing = end && !message;
  const maxTurns = MAX_HISTORY + (closing ? 2 : 0);
  const rawHistory = input.history ?? [];
  if (!Array.isArray(rawHistory) || rawHistory.length > maxTurns) throw invalid(`History is limited to ${MAX_HISTORY} messages`);
  const history: Turn[] = rawHistory.map(item => {
    const turn = body(item, ['role', 'message']);
    if (turn.role !== 'user' && turn.role !== 'assistant') throw invalid('Invalid history role');
    // Assistant replies may be longer than a learner message.
    return { role: turn.role, message: text(turn.message, turn.role === 'user' ? MAX_MESSAGE : 2000) };
  });
  const maxChars = MAX_HISTORY_CHARS + (closing ? MAX_MESSAGE + 2000 : 0);
  if (history.reduce((sum, turn) => sum + turn.message.length, 0) > maxChars) throw invalid('History is too long');
  if (history.length && !message && !end) throw invalid('Send a message or set end');
  if (!history.length && (message || end)) throw invalid('Start a session without message, history or end');
  if (history.length && input.session_id === undefined) throw invalid('session_id is required after the first turn');
  if (!history.length && input.session_id !== undefined) throw invalid('session_id is assigned by the server');
  return {
    session_id: history.length ? uuid(input.session_id) : randomUUID(),
    scenario: input.scenario as Scenario, level: level(input.level), history, message, end,
  };
}
