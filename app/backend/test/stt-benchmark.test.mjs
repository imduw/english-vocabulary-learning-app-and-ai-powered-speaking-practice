import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseWav, percentile, summarize, transcribe, wordErrors } from '../scripts/benchmark-stt.mjs';

test('WER counts substitutions, insertions and deletions, ignoring case and punctuation', () => {
  assert.deepEqual(wordErrors('I don’t like it.', "i DON'T like it"), { errors: 0, words: 4 });
  assert.deepEqual(wordErrors('I try to learn something new', 'I try to learn new'), { errors: 1, words: 6 });
  assert.deepEqual(wordErrors('a b c', 'a x c d'), { errors: 2, words: 3 });
  assert.deepEqual(wordErrors('hello', ''), { errors: 1, words: 1 });
});

function wav({ rate = 16000, channels = 1, bits = 16, data = Buffer.alloc(6400) } = {}) {
  const header = Buffer.alloc(44);
  header.write('RIFF', 0); header.writeUInt32LE(36 + data.length, 4); header.write('WAVEfmt ', 8);
  header.writeUInt32LE(16, 16); header.writeUInt16LE(1, 20); header.writeUInt16LE(channels, 22);
  header.writeUInt32LE(rate, 24); header.writeUInt32LE(rate * channels * bits / 8, 28);
  header.writeUInt16LE(channels * bits / 8, 32); header.writeUInt16LE(bits, 34);
  header.write('data', 36); header.writeUInt32LE(data.length, 40);
  return Buffer.concat([header, data]);
}

test('only 16 kHz mono 16-bit WAV is accepted', () => {
  assert.equal(parseWav(wav()).length, 6400);
  for (const bad of [wav({ rate: 44100 }), wav({ channels: 2 }), wav({ bits: 8 })]) assert.throws(() => parseWav(bad), /16 kHz mono/);
  assert.throws(() => parseWav(wav({ data: Buffer.alloc(0) })), /no audio/);
  assert.throws(() => parseWav(Buffer.from('not audio')), /Not a WAV/);
});

class FakeSocket extends EventTarget {
  static last;
  sent = [];
  constructor(url, protocols) {
    super();
    Object.assign(this, { url, protocols });
    FakeSocket.last = this;
    queueMicrotask(() => this.dispatchEvent(new Event('open')));
  }
  reply(message) { this.dispatchEvent(Object.assign(new Event('message'), { data: JSON.stringify(message) })); }
  send(data) {
    this.sent.push(data);
    if (typeof data !== 'string') return;
    queueMicrotask(() => {
      this.reply({ type: 'Results', is_final: true, start: 0, duration: 0.2, channel: { alternatives: [{ transcript: 'hello world' }] } });
      this.reply({ type: 'Metadata' });
    });
  }
  close() {}
}

test('streams 100 ms chunks, then CloseStream, against a mock provider', async () => {
  let clock = 0;
  const result = await transcribe(Buffer.alloc(6400), 'wss://example.test', 'k', {
    Socket: FakeSocket, wait: async ms => { clock += ms; }, now: () => clock,
  });
  assert.equal(result.text, 'hello world');
  assert.equal(result.finalizeMs, 0);
  assert.deepEqual(FakeSocket.last.protocols, ['token', 'k']);
  assert.deepEqual(FakeSocket.last.sent.map(item => typeof item === 'string' ? item : item.length), [3200, 3200, '{"type":"CloseStream"}']);
});

test('a provider that closes early is a failure, not an empty transcript', async () => {
  class Dropping extends FakeSocket {
    send() { this.dispatchEvent(new Event('close')); }
  }
  await assert.rejects(transcribe(Buffer.alloc(3200), 'wss://example.test', 'k', { Socket: Dropping, wait: async () => {} }), /closed early/);
});

test('summary reports corpus WER, percentiles and failures per group', () => {
  assert.equal(percentile([], 0.5), null);
  const summary = summarize([
    { accent: 'vn', condition: 'quiet', errors: 1, words: 4, finalizeMs: 100, partialLagMs: [200] },
    { accent: 'us', condition: 'quiet', errors: 0, words: 16, finalizeMs: 300, partialLagMs: [400] },
    { accent: 'us', condition: 'noisy', failure: 'timeout' },
  ]);
  assert.equal(summary.overall.wer, 0.05);
  assert.equal(summary.overall.failed, 1);
  assert.deepEqual(summary.overall.finalize_ms, { p50: 100, p95: 300 });
  assert.equal(summary.by_accent.vn.wer, 0.25);
  assert.equal(summary.by_condition.noisy.wer, null);
});
