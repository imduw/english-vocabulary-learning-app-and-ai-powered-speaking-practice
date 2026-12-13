import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Test } from '@nestjs/testing';
import { UnauthorizedException } from '@nestjs/common';
import { AppModule } from '../src/app.module';
import { configureHttp } from '../src/common/http';
import { readConfig } from '../src/config';
import { APP_CONFIG, DatabaseService } from '../src/database/database.service';
import { SupabaseAuthService } from '../src/auth/supabase-auth.service';
import { SPEECH_CLOCK, SPEECH_FETCH, TOKENS_PER_MINUTE } from '../src/speech/speech-token.service';

const KEY = 'dg-server-secret';
type Call = { url: string; init: RequestInit };

async function start(options: { speech?: boolean; provider?: () => Promise<Response> } = {}) {
  const calls: Call[] = [];
  const time = { now: 0 };
  const provider = options.provider ?? (async () => Response.json({ access_token: 'temp-jwt', expires_in: 30 }));
  const module = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(APP_CONFIG).useValue({
      port: 3000, database: {},
      speech: options.speech === false ? undefined : { apiKey: KEY, model: 'nova-3', timeoutMs: 200 },
    })
    .overrideProvider(DatabaseService).useValue({})
    .overrideProvider(SupabaseAuthService).useValue({ verify: async (token: string) => {
      if (!token.startsWith('user-')) throw new UnauthorizedException();
      return token;
    } })
    .overrideProvider(SPEECH_FETCH).useValue(async (url: string, init: RequestInit) => {
      calls.push({ url, init });
      return provider();
    })
    .overrideProvider(SPEECH_CLOCK).useValue(() => time.now)
    .compile();
  const app = module.createNestApplication({ logger: false });
  configureHttp(app);
  await app.listen(0, '127.0.0.1');
  const base = await app.getUrl();
  const post = (body?: unknown, user: string | null = 'user-1') => fetch(base + '/api/v1/speech/token', {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...(user ? { authorization: `Bearer ${user}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { app, post, calls, time };
}

test('speech token: authenticated exchange returns a temporary token and never the key', async () => {
  const { app, post, calls } = await start();
  try {
    const response = await post({ language: 'en-IN' });
    assert.equal(response.status, 200);
    assert.equal(response.headers.get('cache-control'), 'no-store');
    const text = await response.text();
    assert.doesNotMatch(text, new RegExp(KEY));
    const { data } = JSON.parse(text);
    assert.equal(data.access_token, 'temp-jwt');
    assert.equal(data.max_session_seconds, 30);
    const url = new URL(data.websocket_url);
    assert.equal(url.origin + url.pathname, 'wss://api.deepgram.com/v1/listen');
    assert.deepEqual(Object.fromEntries(url.searchParams), {
      model: 'nova-3', language: 'en-IN', encoding: 'linear16', sample_rate: '16000', channels: '1',
      interim_results: 'true', punctuate: 'true', smart_format: 'true', endpointing: '300', mip_opt_out: 'true',
    });
    assert.equal(calls.length, 1);
    assert.equal(calls[0].url, 'https://api.deepgram.com/v1/auth/grant');
    assert.equal((calls[0].init.headers as Record<string, string>).authorization, `Token ${KEY}`);
    assert.equal(calls[0].init.body, '{"ttl_seconds":30}');
    // An empty body selects the default accent.
    const fallback = await (await post()).json() as { data: { websocket_url: string } };
    assert.match(fallback.data.websocket_url, /language=en-US/);
  } finally { await app.close(); }
});

test('speech token: authentication and input validation happen before the provider', async () => {
  const { app, post, calls } = await start();
  try {
    assert.equal((await post({}, null)).status, 401);
    assert.equal((await post({}, 'intruder')).status, 401);
    for (const body of [{ language: 'vi-VN' }, { language: 5 }, { ttl_seconds: 3600 }, ['en-US']]) {
      assert.equal((await post(body)).status, 422, JSON.stringify(body));
    }
    assert.equal(calls.length, 0);
  } finally { await app.close(); }
});

test('speech token: per-user limit answers 429 with Retry-After and then recovers', async () => {
  const { app, post, time } = await start();
  try {
    for (let i = 0; i < TOKENS_PER_MINUTE; i++) assert.equal((await post({})).status, 200);
    time.now = 20000;
    const limited = await post({});
    assert.equal(limited.status, 429);
    assert.equal(limited.headers.get('retry-after'), '40');
    assert.match(await limited.text(), /STT_RATE_LIMITED/);
    assert.equal((await post({}, 'user-2')).status, 200);
    time.now = 60000;
    assert.equal((await post({})).status, 200);
  } finally { await app.close(); }
});

test('speech token: provider failures, timeouts and missing configuration are sanitized 503s', async () => {
  for (const status of [401, 403]) {
    const { app, post } = await start({
      provider: async () => new Response('provider credentials rejected', { status }),
    });
    try {
      const response = await post({});
      assert.equal(response.status, 503);
      assert.match(await response.text(), /STT_CREDENTIALS_REJECTED/);
    } finally { await app.close(); }
  }

  const failures: Array<() => Promise<Response>> = [
    async () => new Response('slow down', { status: 429 }),
    async () => Response.json({ unexpected: true }),
    async () => new Response('<html>', { status: 200 }),
    async () => { throw new DOMException('timed out', 'TimeoutError'); },
  ];
  for (const [index, provider] of failures.entries()) {
    const { app, post } = await start({ provider });
    try {
      const response = await post({});
      assert.equal(response.status, 503);
      const body = await response.text();
      assert.match(body, /STT_UNAVAILABLE/);
      assert.doesNotMatch(body, /slow down|html/);
      if (index === 0) assert.match(body, /"reason":"status_429"/);
    } finally { await app.close(); }
  }
  const { app, post, calls } = await start({ speech: false });
  try {
    const response = await post({});
    assert.equal(response.status, 503);
    assert.match(await response.text(), /STT_NOT_CONFIGURED/);
    assert.equal(calls.length, 0);
  } finally { await app.close(); }
});

test('speech configuration is optional and validated', () => {
  const env = { DATABASE_URL: 'postgres://u:p@127.0.0.1:5432/db', DATABASE_SSL: 'false', NODE_ENV: 'test' };
  assert.equal(readConfig(env).speech, undefined);
  assert.deepEqual(readConfig({ ...env, DEEPGRAM_API_KEY: 'abc' }).speech, { apiKey: 'abc', model: 'nova-3', timeoutMs: 5000 });
  assert.throws(() => readConfig({ ...env, DEEPGRAM_API_KEY: 'abc', DEEPGRAM_MODEL: 'a&callback=x' }), /DEEPGRAM_MODEL/);
  assert.throws(() => readConfig({ ...env, DEEPGRAM_API_KEY: 'a b' }), /DEEPGRAM_API_KEY/);
  assert.throws(() => readConfig({ ...env, DEEPGRAM_API_KEY: 'abc', DEEPGRAM_TIMEOUT_MS: '0' }), /DEEPGRAM_TIMEOUT_MS/);
});
