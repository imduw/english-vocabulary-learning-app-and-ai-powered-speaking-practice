import { Inject, Injectable, Logger } from '@nestjs/common';
import { ApiError as GeminiApiError } from '@google/genai';
import type { AppConfig } from '../config';
import { ApiError } from '../common/api-error';
import { APP_CONFIG } from '../database/database.service';
import { examplesInput, explanationInput, roleplayInput, SCENARIOS } from './ai.input';
import { examplesPrompt, explanationPrompt, roleplayPrompt } from './ai.prompts';
import { AiQuota } from './ai-quota';
import { examplesSchema, explanationSchema, matches, providerSchema, roleplaySchema, Schema } from './ai.schema';
import { AiFeature, GeminiClient, GeminiResult } from './ai.types';

type Failure = 'network' | 'timeout' | 'rate_limited' | 'auth' | 'bad_request' | 'upstream' | 'invalid_output' | 'truncated' | 'blocked';
const RETRYABLE: Failure[] = ['network', 'timeout', 'rate_limited', 'upstream', 'invalid_output'];
/** Longest provider-requested wait we hold the learner's request open for. */
const MAX_RETRY_WAIT_MS = 3000;
const BLOCKED_FINISH = ['SAFETY', 'RECITATION', 'BLOCKLIST', 'PROHIBITED_CONTENT', 'SPII', 'IMAGE_SAFETY'];

class Attempt extends Error {
  constructor(readonly failure: Failure, readonly retryAfterMs?: number) { super(failure); }
}

export interface Generation<T> {
  feature: AiFeature;
  model: string;
  systemInstruction: string;
  data: object;
  schema: Schema;
  maxOutputTokens: number;
  /** Rules a JSON Schema cannot express. */
  check?: (value: T) => boolean;
}

interface Explanation { entries: object[] }
interface Examples { examples: { segments: { text: string; highlight: boolean }[] }[] }
interface Roleplay { turn: { message: string; correction: object | null }; is_completed: boolean; feedback: object | null }

@Injectable()
export class AiService {
  private readonly logger = new Logger(AiService.name);
  private readonly pause = (ms: number) => new Promise<void>(resolve => setTimeout(resolve, ms));
  constructor(
    @Inject(APP_CONFIG) private readonly config: AppConfig,
    private readonly gemini: GeminiClient,
    private readonly quota: AiQuota,
  ) {}

  async explain(user: string, body: unknown) {
    const input = explanationInput(body);
    const result = await this.run(user, ai => this.generate<Explanation>({
      feature: 'explanation', model: ai.vocabularyModel, systemInstruction: explanationPrompt,
      data: input, schema: explanationSchema, maxOutputTokens: 4096,
    }));
    return { word: input.word, level: input.level, entries: result.entries };
  }

  async examples(user: string, body: unknown) {
    const input = examplesInput(body);
    const result = await this.run(user, ai => this.generate<Examples>({
      feature: 'examples', model: ai.vocabularyModel, systemInstruction: examplesPrompt,
      data: input, schema: examplesSchema, maxOutputTokens: 2048,
      check: value => value.examples.every(example => example.segments.some(s => s.highlight && s.text.trim())),
    }));
    return { word: input.word, level: input.level, examples: result.examples };
  }

  async roleplay(user: string, body: unknown) {
    const input = roleplayInput(body);
    const result = await this.run(user, ai => this.generate<Roleplay>({
      feature: 'roleplay', model: ai.roleplayModel, systemInstruction: roleplayPrompt,
      data: {
        ...SCENARIOS[input.scenario], level: input.level, history: input.history,
        learner_message: input.message, end_requested: input.end,
      },
      schema: roleplaySchema, maxOutputTokens: 2048,
      check: value => value.turn.message.trim() !== '' && value.is_completed === (value.feedback !== null)
        && (input.history.length > 0 || !value.is_completed) && (!input.end || value.is_completed),
    }));
    return {
      session_id: input.session_id, scenario: input.scenario,
      turn: { role: 'assistant', ...result.turn },
      is_completed: result.is_completed, feedback: result.feedback,
    };
  }

  /** Entry point for other AI features: same quota, retry and validation. */
  structured<T>(user: string, generation: Omit<Generation<T>, 'model'>): Promise<T> {
    return this.run(user, ai => this.generate<T>({ ...generation, model: ai.roleplayModel }));
  }

  private async run<T>(user: string, work: (ai: NonNullable<AppConfig['ai']>) => Promise<T>): Promise<T> {
    const ai = this.config.ai;
    if (!ai) throw new ApiError(503, 'AI_UNAVAILABLE', 'AI is not available');
    const release = this.quota.acquire(user);
    try { return await work(ai); } finally { release(); }
  }

  /** At most two provider calls per learner request, whatever the failures are. */
  private async generate<T>(generation: Generation<T>): Promise<T> {
    for (let attempt = 1; ; attempt++) {
      const started = performance.now();
      try {
        return await this.attempt(generation);
      } catch (error) {
        const failed = error instanceof Attempt ? error : new Attempt('network');
        // Reason codes only: never log prompts, replies, provider messages or keys.
        this.logger.warn({
          event: 'ai_attempt_failed', feature: generation.feature, model: generation.model,
          reason: failed.failure, attempt, durationMs: Math.round(performance.now() - started),
        });
        const wait = failed.retryAfterMs ?? (failed.failure === 'invalid_output' ? 0 : 500);
        if (attempt >= 2 || !RETRYABLE.includes(failed.failure) || wait > MAX_RETRY_WAIT_MS) throw this.clientError(failed);
        await this.pause(wait);
      }
    }
  }

  private async attempt<T>(generation: Generation<T>): Promise<T> {
    const controller = new AbortController();
    let timer: NodeJS.Timeout | undefined;
    let result: GeminiResult;
    const started = performance.now();
    try {
      // The race guarantees the deadline even if the transport ignores the signal.
      const deadline = new Promise<never>((_resolve, reject) => {
        timer = setTimeout(() => { reject(new Attempt('timeout')); controller.abort(); }, this.config.ai!.timeoutMs);
      });
      result = await Promise.race([deadline, this.gemini.generate({
        model: generation.model,
        systemInstruction: generation.systemInstruction,
        userContent: JSON.stringify(generation.data),
        responseSchema: providerSchema(generation.schema),
        maxOutputTokens: generation.maxOutputTokens,
        signal: controller.signal,
      })]);
    } catch (error) {
      throw this.classify(error, controller.signal.aborted);
    } finally {
      clearTimeout(timer);
    }
    this.logger.log({
      event: 'ai_usage', feature: generation.feature, model: generation.model,
      durationMs: Math.round(performance.now() - started), ...result.usage,
    });
    if (result.blockReason || BLOCKED_FINISH.includes(result.finishReason ?? '')) throw new Attempt('blocked');
    // The same budget would be exceeded again, so truncation is not retried.
    if (result.finishReason === 'MAX_TOKENS') throw new Attempt('truncated');
    let value: unknown;
    try { value = JSON.parse(result.text ?? ''); } catch { throw new Attempt('invalid_output'); }
    if (!matches(generation.schema, value) || generation.check?.(value as T) === false) throw new Attempt('invalid_output');
    return value as T;
  }

  private classify(error: unknown, timedOut: boolean): Attempt {
    if (error instanceof Attempt) return error;
    if (timedOut) return new Attempt('timeout');
    if (error instanceof GeminiApiError) {
      const { status } = error;
      if (status === 429) {
        const seconds = /"retryDelay"\s*:\s*"(\d+(?:\.\d+)?)s"/.exec(error.message)?.[1];
        return new Attempt('rate_limited', seconds ? Math.ceil(Number(seconds) * 1000) : undefined);
      }
      if (status === 401 || status === 403) return new Attempt('auth');
      if (status === 408 || status === 504) return new Attempt('timeout');
      if (status >= 500) return new Attempt('upstream');
      return new Attempt('bad_request');
    }
    return new Attempt('network');
  }

  private clientError(failed: Attempt): ApiError {
    if (failed.failure === 'rate_limited') {
      return new ApiError(429, 'AI_PROVIDER_BUSY', 'AI is busy; retry later',
        { retry_after_seconds: Math.max(1, Math.ceil((failed.retryAfterMs ?? 30000) / 1000)) });
    }
    if (failed.failure === 'blocked') return new ApiError(422, 'AI_CONTENT_BLOCKED', 'This content cannot be processed');
    // The HTTP filter hides 5xx details from clients; the log above keeps the reason.
    return new ApiError(503, 'AI_UNAVAILABLE', 'AI is temporarily unavailable');
  }
}
