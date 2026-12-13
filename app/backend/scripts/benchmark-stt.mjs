// STT benchmark (NGU-06): word error rate and latency against the real provider,
// using the same streaming parameters as the app. See docs/speech-to-text.md.
//   npm run benchmark:stt -- <manifest.json> [report.json]
import { readFile, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { cpus, platform, release } from 'node:os';
import { pathToFileURL } from 'node:url';

export function normalizeWords(text) {
  return text.toLowerCase().replaceAll('’', "'").replace(/[^\p{L}\p{N}' ]+/gu, ' ')
    .split(/\s+/).map(word => word.replace(/^'+|'+$/g, '')).filter(Boolean);
}

/** Word-level edit distance: substitutions + insertions + deletions. */
export function wordErrors(reference, hypothesis) {
  const ref = normalizeWords(reference), hyp = normalizeWords(hypothesis);
  let row = Array.from({ length: hyp.length + 1 }, (_, i) => i);
  for (let i = 1; i <= ref.length; i++) {
    const next = [i];
    for (let j = 1; j <= hyp.length; j++) {
      next[j] = Math.min(row[j] + 1, next[j - 1] + 1, row[j - 1] + (ref[i - 1] === hyp[j - 1] ? 0 : 1));
    }
    row = next;
  }
  return { errors: row[hyp.length], words: ref.length };
}

/** Returns the PCM payload of a 16 kHz mono 16-bit WAV file. */
export function parseWav(buffer) {
  if (buffer.length < 12 || buffer.toString('ascii', 0, 4) !== 'RIFF' || buffer.toString('ascii', 8, 12) !== 'WAVE') {
    throw new Error('Not a WAV file');
  }
  let format;
  for (let at = 12; at + 8 <= buffer.length;) {
    const id = buffer.toString('ascii', at, at + 4), size = buffer.readUInt32LE(at + 4);
    if (id === 'fmt ') {
      format = { codec: buffer.readUInt16LE(at + 8), channels: buffer.readUInt16LE(at + 10),
        rate: buffer.readUInt32LE(at + 12), bits: buffer.readUInt16LE(at + 22) };
    }
    if (id === 'data') {
      if (!format || format.codec !== 1 || format.channels !== 1 || format.rate !== 16000 || format.bits !== 16) {
        throw new Error('WAV must be PCM 16 kHz mono 16-bit (ffmpeg -i in -ar 16000 -ac 1 -c:a pcm_s16le out.wav)');
      }
      const data = buffer.subarray(at + 8, at + 8 + size);
      if (!data.length) throw new Error('WAV has no audio');
      return data;
    }
    at += 8 + size + (size % 2);
  }
  throw new Error('WAV has no data chunk');
}

const CHUNK_BYTES = 3200; // 100 ms
const sleep = ms => new Promise(done => setTimeout(done, ms));

/** Streams one recording at real-time pace, like a learner speaking. */
export async function transcribe(pcm, url, apiKey, { Socket = WebSocket, wait = sleep, now = () => performance.now(), timeoutMs = 15000 } = {}) {
  // Node's WebSocket cannot set headers; the provider also accepts the key as a subprotocol.
  const socket = new Socket(url, ['token', apiKey]);
  const segments = [], lags = [], sent = [];
  let closedAt, finishedAt, timer;
  const done = new Promise((ok, fail) => {
    timer = setTimeout(() => fail(new Error('Provider timeout')), timeoutMs + pcm.length / 32);
    socket.addEventListener('message', event => {
      const message = JSON.parse(event.data);
      if (message.type === 'Metadata' && closedAt !== undefined) { finishedAt = now(); ok(); }
      if (message.type !== 'Results') return;
      const text = message.channel.alternatives[0].transcript.trim();
      if (!text) return;
      const end = (message.start + message.duration) * 1000;
      const chunk = sent.find(item => item.audioMs >= end - 1);
      if (chunk && closedAt === undefined) lags.push(now() - chunk.at);
      if (message.is_final) segments.push(text);
    });
    socket.addEventListener('error', () => fail(new Error('Provider connection failed')));
    socket.addEventListener('close', () => {
      if (closedAt === undefined) fail(new Error('Provider closed early'));
      else { finishedAt ??= now(); ok(); }
    });
  });
  done.catch(() => {});
  try {
    await Promise.race([new Promise(open => socket.addEventListener('open', open)), done]);
    for (let at = 0; at < pcm.length; at += CHUNK_BYTES) {
      const chunk = pcm.subarray(at, at + CHUNK_BYTES);
      await wait(chunk.length / 32);
      socket.send(chunk);
      sent.push({ audioMs: (at + chunk.length) / 32, at: now() });
    }
    closedAt = now();
    socket.send(JSON.stringify({ type: 'CloseStream' }));
    await done;
    return { text: segments.join(' '), finalizeMs: finishedAt - closedAt, partialLagMs: lags };
  } finally {
    clearTimeout(timer);
    socket.close();
  }
}

export function percentile(values, p) {
  if (!values.length) return null;
  const sorted = [...values].sort((a, b) => a - b);
  return Math.round(sorted[Math.max(0, Math.ceil(p * sorted.length) - 1)]);
}

/** Corpus WER (total errors / total words) and latency, per group. */
export function summarize(results) {
  const summary = items => {
    const ok = items.filter(item => !item.failure);
    const words = ok.reduce((sum, item) => sum + item.words, 0);
    const finalize = ok.map(item => item.finalizeMs), lag = ok.flatMap(item => item.partialLagMs);
    return {
      samples: items.length, failed: items.length - ok.length, words,
      wer: words ? ok.reduce((sum, item) => sum + item.errors, 0) / words : null,
      finalize_ms: { p50: percentile(finalize, 0.5), p95: percentile(finalize, 0.95) },
      partial_lag_ms: { p50: percentile(lag, 0.5), p95: percentile(lag, 0.95) },
    };
  };
  const groups = key => Object.fromEntries([...new Set(results.map(item => item[key]))]
    .map(value => [value, summary(results.filter(item => item[key] === value))]));
  return { overall: summary(results), by_accent: groups('accent'), by_condition: groups('condition') };
}

async function main() {
  const [manifestPath, reportPath = 'stt-benchmark-report.json'] = process.argv.slice(2);
  const apiKey = process.env.DEEPGRAM_API_KEY;
  if (!manifestPath || !apiKey) throw new Error('Usage: DEEPGRAM_API_KEY=... npm run benchmark:stt -- <manifest.json> [report.json]');
  const manifest = JSON.parse(await readFile(manifestPath, 'utf8'));
  if (!Array.isArray(manifest.samples) || !manifest.samples.length) throw new Error('Manifest needs a non-empty samples array');
  const { listenUrl } = await import('../dist/src/speech/speech-token.service.js');
  const model = process.env.DEEPGRAM_MODEL || 'nova-3';
  const results = [];
  for (const sample of manifest.samples) {
    const { id, file, reference, accent = 'unknown', condition = 'unknown', language = 'en-US' } = sample;
    const base = { id, accent, condition, language, reference };
    try {
      const pcm = parseWav(await readFile(resolve(dirname(manifestPath), file)));
      const result = await transcribe(pcm, listenUrl(model, language), apiKey);
      results.push({ ...base, ...result, ...wordErrors(reference, result.text), audio_seconds: pcm.length / 32000 });
    } catch (error) {
      results.push({ ...base, failure: error.message });
    }
    process.stderr.write(`${results.length}/${manifest.samples.length} ${id}\n`);
  }
  const report = {
    generated_at: new Date().toISOString(), provider: 'deepgram', model,
    host: { node: process.version, os: `${platform()} ${release()}`, cpu: cpus()[0]?.model },
    dataset: manifest.dataset ?? null, network: manifest.network ?? null,
    note: 'Measured from this machine, not from a phone. Capture and Android processing time are not included.',
    summary: summarize(results), results,
  };
  await writeFile(reportPath, JSON.stringify(report, null, 2) + '\n');
  console.log(JSON.stringify(report.summary.overall));
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
