import { Inject, Injectable, Logger } from '@nestjs/common';
import { AppConfig } from '../config';
import { ApiError } from '../common/api-error';
import { APP_CONFIG } from '../database/database.service';

export const SPEECH_LANGUAGES = ['en-US', 'en-GB', 'en-AU', 'en-IN', 'en-NZ'] as const;
export type SpeechLanguage = typeof SPEECH_LANGUAGES[number];
export const SPEECH_FETCH = Symbol('SPEECH_FETCH');
export const SPEECH_CLOCK = Symbol('SPEECH_CLOCK');

export const GRANT_URL = 'https://api.deepgram.com/v1/auth/grant';
export const LISTEN_URL = 'wss://api.deepgram.com/v1/listen';
/** The token only has to be valid while the WebSocket is being opened. */
export const TOKEN_TTL_SECONDS = 30;
export const MAX_SESSION_SECONDS = 30;
export const TOKENS_PER_MINUTE = 10;

export interface SpeechToken {
  access_token: string;
  expires_in: number;
  websocket_url: string;
  max_session_seconds: number;
}

/** Accepts `{}` or `{ "language": "en-GB" }`; everything else is rejected. */
export function parseSpeechTokenInput(body: unknown): SpeechLanguage {
  if (body === undefined || body === null) return 'en-US';
  if (typeof body !== 'object' || Array.isArray(body) || Object.keys(body).some(key => key !== 'language')) {
    throw new ApiError(422, 'VALIDATION_ERROR', 'Only the language field is accepted');
  }
  const language = (body as { language?: unknown }).language ?? 'en-US';
  if (!SPEECH_LANGUAGES.includes(language as SpeechLanguage)) {
    throw new ApiError(422, 'VALIDATION_ERROR', 'Unsupported language', { supported: [...SPEECH_LANGUAGES] });
  }
  return language as SpeechLanguage;
}

/**
 * Exchanges the server-held Deepgram key for a short-lived token. Audio never
 * passes through this backend: the app streams it straight to the provider.
 */
@Injectable()
export class SpeechTokenService {
  private readonly logger = new Logger(SpeechTokenService.name);
  private readonly windows = new Map<string, { start: number; count: number }>();

  constructor(
    @Inject(APP_CONFIG) private readonly config: AppConfig,
    @Inject(SPEECH_FETCH) private readonly http: typeof fetch,
    @Inject(SPEECH_CLOCK) private readonly clock: () => number,
  ) {}

  async issue(userId: string, language: SpeechLanguage): Promise<SpeechToken> {
    const speech = this.config.speech;
    if (!speech) throw new ApiError(503, 'STT_NOT_CONFIGURED', 'Speech recognition is not configured');
    this.consume(userId);

    let response: Response;
    let payload: unknown;
    try {
      response = await this.http(GRANT_URL, {
        method: 'POST',
        headers: { authorization: `Token ${speech.apiKey}`, 'content-type': 'application/json' },
        body: JSON.stringify({ ttl_seconds: TOKEN_TTL_SECONDS }),
        redirect: 'error',
        signal: AbortSignal.timeout(speech.timeoutMs),
      });
      payload = response.ok ? await response.json() : undefined;
    } catch {
      throw this.unavailable('network');
    }
    if (!response.ok) {
      if (response.status === 401 || response.status === 403) {
        throw this.credentialsRejected(`status_${response.status}`);
      }
      throw this.unavailable(`status_${response.status}`);
    }
    const grant = payload as { access_token?: unknown; expires_in?: unknown } | null;
    if (!grant || typeof grant.access_token !== 'string' || !grant.access_token) {
      throw this.unavailable('invalid_response');
    }
    return {
      access_token: grant.access_token,
      expires_in: typeof grant.expires_in === 'number' ? grant.expires_in : TOKEN_TTL_SECONDS,
      websocket_url: listenUrl(speech.model, language),
      max_session_seconds: MAX_SESSION_SECONDS,
    };
  }

  private consume(userId: string): void {
    const now = this.clock();
    for (const [id, window] of this.windows) if (now - window.start >= 60000) this.windows.delete(id);
    let window = this.windows.get(userId);
    if (!window) {
      if (this.windows.size >= 10000) throw new ApiError(503, 'STT_BUSY', 'Speech recognition is busy');
      window = { start: now, count: 0 };
      this.windows.set(userId, window);
    }
    if (window.count >= TOKENS_PER_MINUTE) {
      throw new ApiError(429, 'STT_RATE_LIMITED', 'Too many speech sessions', {
        retry_after_seconds: Math.max(1, Math.ceil((window.start + 60000 - now) / 1000)),
      });
    }
    window.count++;
  }

  private unavailable(reason: string): ApiError {
    // The reason is a fixed label: never log the key, the token or provider bodies.
    this.logger.warn({ event: 'speech_grant_failed', reason });
    return new ApiError(
      503,
      'STT_UNAVAILABLE',
      'Speech recognition is unavailable',
      { reason },
    );
  }

  private credentialsRejected(reason: string): ApiError {
    this.logger.warn({ event: 'speech_grant_failed', reason });
    return new ApiError(
      503,
      'STT_CREDENTIALS_REJECTED',
      'Speech recognition credentials were rejected',
    );
  }
}

export function listenUrl(model: string, language: SpeechLanguage): string {
  const url = new URL(LISTEN_URL);
  url.search = new URLSearchParams({
    model,
    language,
    encoding: 'linear16',
    sample_rate: '16000',
    channels: '1',
    interim_results: 'true',
    punctuate: 'true',
    smart_format: 'true',
    endpointing: '300',
    // Do not let learner audio be used for the provider's model improvement.
    mip_opt_out: 'true',
  }).toString();
  return url.toString();
}
