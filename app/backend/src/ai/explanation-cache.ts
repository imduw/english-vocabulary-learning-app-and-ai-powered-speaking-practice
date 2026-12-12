import { Inject, Injectable } from '@nestjs/common';
import type { AppConfig } from '../config';
import { APP_CONFIG } from '../database/database.service';

const MAX_ENTRIES = 2000;

/**
 * Validated AI explanations shared by all accounts, because the answer depends
 * only on word, level and language. Least recently used entries leave first.
 * In memory and per process.
 */
@Injectable()
export class ExplanationCache {
  private readonly entries = new Map<string, { expires: number; value: object[] }>();
  constructor(@Inject(APP_CONFIG) private readonly config: AppConfig) {}

  get(key: string, now = Date.now()): object[] | undefined {
    const entry = this.entries.get(key);
    if (!entry) return undefined;
    this.entries.delete(key);
    if (entry.expires <= now) return undefined;
    this.entries.set(key, entry); // Map order doubles as recency order.
    return entry.value;
  }

  set(key: string, value: object[], now = Date.now()): void {
    if (!this.config.ai) return;
    this.entries.delete(key);
    if (this.entries.size >= MAX_ENTRIES) this.entries.delete(this.entries.keys().next().value!);
    this.entries.set(key, { expires: now + this.config.ai.cacheTtlMs, value });
  }
}
