// Manual NGU-03 evaluation against the real API: latency plus replies for human
// review of grammar and teaching clarity. Spends quota and is never run by tests.
//   npm run ai:evaluate
import { createRequire } from 'node:module';
import { writeFile } from 'node:fs/promises';

const require = createRequire(import.meta.url);
require('reflect-metadata');
const { Logger } = require('@nestjs/common');
const { readConfig } = require('../dist/src/config');
const { AiService } = require('../dist/src/ai/ai.service');
const { AiQuota } = require('../dist/src/ai/ai-quota');
const { ExplanationCache } = require('../dist/src/ai/explanation-cache');
const { DictionaryFallback } = require('../dist/src/ai/dictionary-fallback.service');
const { GoogleGeminiClient } = require('../dist/src/ai/gemini.client');

if (!process.env.GEMINI_API_KEY) { console.error('GEMINI_API_KEY is not set'); process.exit(1); }
Logger.overrideLogger(false);
const config = readConfig({
  DATABASE_URL: 'postgresql://unused:unused@127.0.0.1:5432/unused', DATABASE_SSL: 'false', ...process.env,
  AI_REQUESTS_PER_MINUTE: '1000', AI_REQUESTS_PER_DAY: '1000',
});
const service = new AiService(config, new GoogleGeminiClient(config), new AiQuota(config), new ExplanationCache(config), new DictionaryFallback());

const samples = [
  ['apple', 'A1'], ['book', 'A1'], ['travel', 'A2'], ['borrow', 'A2'], ['abandon', 'B1'],
  ['run', 'B1'], ['reluctant', 'B2'], ['take off', 'B2'], ['ubiquitous', 'C1'], ['nuance', 'C2'],
];
const results = [];
for (const [word, level] of samples) {
  for (const round of ['new', 'cached']) {
    const started = performance.now();
    try {
      const reply = await service.explain('evaluation', { word, level });
      results.push({ word, level, round, source: reply.source, ms: Math.round(performance.now() - started), reply });
    } catch (error) {
      results.push({ word, level, round, source: 'error', ms: Math.round(performance.now() - started), code: error.code });
    }
    const last = results.at(-1);
    console.log(`${word} ${level} ${round}: ${last.source} ${last.ms} ms`);
  }
}
for (const [source, limit] of [['ai', 2000], ['cache', 100]]) {
  const times = results.filter(r => r.source === source).map(r => r.ms).sort((a, b) => a - b);
  if (!times.length) { console.log(`${source}: no successful calls`); process.exitCode = 1; continue; }
  const at = p => times[Math.ceil(p * times.length) - 1];
  console.log(`${source}: n=${times.length} p50=${at(0.5)} ms p95=${at(0.95)} ms max=${times.at(-1)} ms (target < ${limit} ms)`);
  if (times.at(-1) >= limit) process.exitCode = 1;
}
await writeFile('ai-evaluation.local.json', JSON.stringify(results, null, 2));
console.log('Review the replies in ai-evaluation.local.json');
