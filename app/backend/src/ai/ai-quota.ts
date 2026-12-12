import { Inject, Injectable } from '@nestjs/common';
import type { AppConfig } from '../config';
import { ApiError } from '../common/api-error';
import { APP_CONFIG } from '../database/database.service';

interface Usage { day: number; dayCount: number; minuteStart: number; minuteCount: number; active: boolean }
const DAY = 86_400_000;
const MAX_USERS = 10000;

/**
 * Per-account limits, keyed by the verified JWT subject. In memory and per
 * process: restarts reset it, and several replicas need a shared store.
 */
@Injectable()
export class AiQuota {
  private readonly users = new Map<string, Usage>();
  constructor(@Inject(APP_CONFIG) private readonly config: AppConfig) {}

  /** Counts one learner request and returns the function that frees its slot. */
  acquire(user: string, now = Date.now()): () => void {
    const { requestsPerMinute, requestsPerDay } = this.config.ai!;
    const day = Math.floor(now / DAY);
    let usage = this.users.get(user);
    if (!usage) {
      if (this.users.size >= MAX_USERS) {
        for (const [id, old] of this.users) if (old.day !== day && !old.active) this.users.delete(id);
        if (this.users.size >= MAX_USERS) throw new ApiError(503, 'AI_BUSY', 'AI is busy; retry later');
      }
      usage = { day, dayCount: 0, minuteStart: now, minuteCount: 0, active: false };
      this.users.set(user, usage);
    }
    if (usage.day !== day) { usage.day = day; usage.dayCount = 0; }
    if (now - usage.minuteStart >= 60000) { usage.minuteStart = now; usage.minuteCount = 0; }
    const limited = (code: string, message: string, ms: number) =>
      new ApiError(429, code, message, { retry_after_seconds: Math.max(1, Math.ceil(ms / 1000)) });
    if (usage.active) throw limited('AI_REQUEST_IN_PROGRESS', 'Wait for the previous AI request to finish', 1000);
    if (usage.dayCount >= requestsPerDay) throw limited('AI_DAILY_QUOTA_EXCEEDED', 'Daily AI quota reached', (day + 1) * DAY - now);
    if (usage.minuteCount >= requestsPerMinute) throw limited('AI_RATE_LIMITED', 'Too many AI requests', usage.minuteStart + 60000 - now);
    usage.dayCount++;
    usage.minuteCount++;
    usage.active = true;
    const held = usage;
    return () => { held.active = false; };
  }
}
