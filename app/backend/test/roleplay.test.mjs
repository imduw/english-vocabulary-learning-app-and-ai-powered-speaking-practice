import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { PGlite } from '@electric-sql/pglite';
import { Logger } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { AppModule } from '../dist/src/app.module.js';
import { APP_CONFIG, DatabaseService } from '../dist/src/database/database.service.js';
import { SupabaseAuthService } from '../dist/src/auth/supabase-auth.service.js';
import { configureHttp } from '../dist/src/common/http.js';
import { readConfig } from '../dist/src/config.js';
import { GeminiClient } from '../dist/src/ai/ai.types.js';
import { PERSONAS } from '../dist/src/ai/roleplay/personas.js';
import { RoleplayRepository } from '../dist/src/ai/roleplay/roleplay.repository.js';
import { contextWindow, MAX_EXCHANGES } from '../dist/src/ai/roleplay/roleplay.service.js';
import { occurrences } from '../dist/src/ai/roleplay/vocabulary-usage.js';
import { loadMigrations, runMigrations } from '../scripts/migration-runner.mjs';

Logger.overrideLogger(false);
const A = '10000000-0000-4000-8000-000000000001', B = '10000000-0000-4000-8000-000000000002';

const turn = (message = 'Sure. Anything else?', extra = {}) => ({ message, correction: null, suggest_end: false, ...extra });
const assessment = { rating: 'good', comment: 'Ổn' };
const report = {
  grammar: assessment, vocabulary: assessment, coherence: assessment,
  grammar_mistakes: [{ original: 'I wants', correction: 'I want', explanation: 'Chia động từ' }, { original: 'never said this', correction: 'x', explanation: 'x' }],
  natural_alternatives: [{ original: 'give me coffee', suggestion: 'Could I have a coffee?', explanation: 'Lịch sự hơn' }],
  encouragement: 'Tốt lắm', next_steps: ['Luyện câu hỏi'],
};
const generatedScenario = {
  title: 'Checking into a hotel',
  context: 'You arrive at a hotel in the evening and need to check in.',
  ai_role: 'a hotel receptionist',
  learner_role: 'a guest',
  goal: 'Complete check-in and clarify the room and breakfast details.',
  talking_points: ['Reservation name', 'Room facilities', 'Breakfast time'],
  opening_approach: 'Greet the guest and ask for the reservation name.',
};

test('vocabulary tracking counts inflections and phrases, not lookalikes', () => {
  for (const [word, message, count] of [
    ['order', 'I ordered two orders.', 2], ['carry', 'She carries it, carried it', 2], ['make', 'I am making it; you made it', 2],
    ['stop', 'It stopped, stopping at the bus stop', 3], ['take off', 'The plane took off. Takes off!', 2], ['take off', 'Take it off', 0],
    ['bus stop', 'Two bus stops', 1], ['car', 'I cared about the card', 0], ['car', 'My car’s cars', 2], ['go', 'He went and goes', 2],
    ['visit', 'We visited', 1], ['die', 'dying', 1], ['see', 'seeing', 1], ['latte', 'A LATTE, please', 1],
    ['constructor', 'a constructor', 1], ['cà phê', 'Một Cà Phê', 1], ['!!!', 'anything', 0], ['cat', 'concatenate', 0],
  ]) assert.equal(occurrences(word, message), count, `${word} in ${message}`);
});

test('context window keeps the newest messages within both limits', () => {
  const many = Array.from({ length: 61 }, (_, i) => ({ role: 'user', message: 'm' + i }));
  assert.equal(contextWindow(many).length, 24);
  assert.equal(contextWindow(many).at(-1).message, 'm60');
  const long = Array.from({ length: 30 }, () => ({ role: 'user', message: 'x'.repeat(1000) }));
  assert.equal(contextWindow(long).length, 16);
});

test('role-play sessions over HTTP with PostgreSQL constraints and RLS', async t => {
  const db = new PGlite();
  await db.exec('CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY)');
  await runMigrations({ query: (sql, params) => params ? db.query(sql, params) : db.exec(sql).then(r => r.at(-1)) },
    await loadMigrations(new URL('../database/migrations/', import.meta.url)));
  await db.query('INSERT INTO auth.users(id) VALUES ($1),($2)', [A, B]);
  const database = {
    withUser: (id, work) => db.transaction(async tx => {
      await tx.exec('SET LOCAL ROLE vocabulary_api');
      await tx.query("SELECT set_config('app.user_id',$1,true)", [id]);
      return work({ query: async (sql, params) => { const r = await tx.query(sql, params); return { ...r, rowCount: r.rows.length || r.affectedRows || 0 }; } });
    }),
    ping: async () => {},
  };

  // Every provider call is recorded; `next` overrides the reply for one call.
  const calls = [], next = [];
  const gemini = {
    generate: async request => {
      calls.push({ ...request, data: JSON.parse(request.userContent) });
      const step = next.shift();
      if (step instanceof Error) throw step;
      if (typeof step === 'function') return step(request);
      const value = step ?? (request.responseSchema.properties.transcript || request.responseSchema.properties.grammar ? report : turn());
      return { text: typeof value === 'string' ? value : JSON.stringify(value), finishReason: 'STOP' };
    },
  };
  const config = readConfig({
    DATABASE_URL: 'postgresql://demo:demo@127.0.0.1:5432/v', DATABASE_SSL: 'false', GEMINI_API_KEY: 'fake-key',
    AI_REQUESTS_PER_MINUTE: '1000', AI_REQUESTS_PER_DAY: '1000', AI_TIMEOUT_MS: '200',
  });
  const module = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(APP_CONFIG).useValue(config)
    .overrideProvider(DatabaseService).useValue(database)
    .overrideProvider(GeminiClient).useValue(gemini)
    .overrideProvider(SupabaseAuthService).useValue({ verify: async token => token === 'A' ? A : B }).compile();
  const app = module.createNestApplication({ logger: false });
  configureHttp(app);
  await app.listen(0, '127.0.0.1');
  const origin = await app.getUrl();
  const api = async (method, path, body, user = 'A') => {
    const response = await fetch(origin + '/api/v1/' + path, {
      method, headers: { 'content-type': 'application/json', ...(user ? { authorization: 'Bearer ' + user } : {}) },
      ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
    });
    return { ...await response.json(), status: response.status };
  };
  const sessions = 'ai/roleplay/sessions';
  const open = async (body = { persona: 'barista' }) => {
    const response = await api('POST', sessions, body);
    assert.equal(response.status, 201, JSON.stringify(response.error));
    return response.data;
  };
  const say = (id, message, extra = {}, user = 'A') => api('POST', `${sessions}/${id}/messages`, { message, ...extra }, user);

  try {
    const deck = randomUUID(), coffee = randomUUID(), order = randomUUID(), otherDeck = randomUUID(), otherCard = randomUUID();
    assert.equal((await api('POST', 'decks', { id: deck, name: 'Café' })).status, 201);
    for (const [id, word] of [[coffee, 'coffee'], [order, 'order']]) {
      assert.equal((await api('POST', 'vocabulary', { id, deck_id: deck, word, meaning: 'x' })).status, 201);
    }
    await api('GET', 'user/profile', undefined, 'B');
    await api('POST', 'decks', { id: otherDeck, name: 'B' }, 'B');
    await api('POST', 'vocabulary', { id: otherCard, deck_id: otherDeck, word: 'secret', meaning: 'x' }, 'B');

    await t.test('every route requires authentication', async () => {
      const id = randomUUID();
      for (const [method, path] of [['GET', 'ai/roleplay/personas'], ['POST', 'ai/roleplay/scenarios'], ['POST', sessions], ['GET', sessions], ['GET', `${sessions}/${id}`], ['DELETE', `${sessions}/${id}`],
        ['POST', `${sessions}/${id}/messages`], ['POST', `${sessions}/${id}/end`]]) {
        assert.equal((await api(method, path, undefined, null)).status, 401, path);
      }
      assert.equal(calls.length, 0);
    });

    await t.test('create and retrieve with flashcard target words', async () => {
      const session = await open({ persona: 'barista', level: 'A2', card_ids: [coffee, order] });
      assert.equal(session.status, 'active');
      assert.equal(session.exchanges, 0);
      assert.deepEqual(session.vocabulary.map(v => [v.word, v.used_count]).sort(), [['coffee', 0], ['order', 0]]);
      assert.equal(session.messages.length, 1);
      assert.deepEqual(calls.at(-1).data.practice_words.sort(), ['coffee', 'order']);
      assert.deepEqual((await api('GET', `${sessions}/${session.session_id}`)).data, session);
      const listed = (await api('GET', sessions + '?limit=1')).data;
      assert.equal(listed.items[0].session_id, session.session_id);
      assert.equal(listed.items[0].messages, undefined);
      // Without card_ids the learner's own cards are picked automatically.
      assert.deepEqual((await open()).vocabulary.map(v => v.word).sort(), ['coffee', 'order']);
      assert.deepEqual((await open({ persona: 'friend', deck_id: deck })).vocabulary.length, 2);
      assert.deepEqual((await open({ persona: 'friend', card_ids: [] })).vocabulary, []);
      assert.equal((await api('GET', sessions + '?limit=1')).data.pagination.has_more, true);
      assert.deepEqual((await api('GET', sessions, undefined, 'B')).data.items, []);
    });

    await t.test('personas have their own server-owned instructions', async () => {
      const listed = (await api('GET', 'ai/roleplay/personas')).data;
      assert.deepEqual(listed.map(p => p.id), ['barista', 'airport_staff', 'job_interviewer', 'friend']);
      const prompts = [];
      for (const { id } of listed) {
        await open({ persona: id });
        prompts.push(calls.at(-1).systemInstruction);
        assert.ok(calls.at(-1).systemInstruction.includes(PERSONAS[id].ai_role));
      }
      assert.equal(new Set(prompts).size, 4);
    });

    await t.test('AI-generated scenarios are previewable and persist with the session', async () => {
      next.push(generatedScenario);
      const description = 'I am checking into a hotel after a late flight';
      const preview = await api('POST', 'ai/roleplay/scenarios', {
        description, level: 'A2',
      });
      assert.equal(preview.status, 201);
      assert.deepEqual(preview.data, generatedScenario);
      assert.equal(calls.at(-1).thinking, 'minimal');
      assert.equal(calls.at(-1).data.description, description);
      assert.equal(calls.at(-1).data.level, 'A2');
      assert.match(calls.at(-1).systemInstruction, /scenario description/i);

      next.push(turn('Good evening. May I have the name on your reservation?'));
      const created = await api('POST', sessions, {
        description, scenario: preview.data, level: 'A2',
      });
      assert.equal(created.status, 201);
      assert.equal(created.data.persona, generatedScenario.title);
      assert.deepEqual(created.data.scenario, generatedScenario);
      assert.equal(created.data.level, 'A2');
      assert.equal(calls.at(-1).thinking, 'minimal');
      assert.equal(calls.at(-1).maxOutputTokens, 1024);
      assert.deepEqual(calls.at(-1).data.scenario, generatedScenario);
      assert.equal(calls.at(-1).data.level, 'A2');
      assert.match(calls.at(-1).systemInstruction, /stay in those roles/i);

      next.push(turn('Could you show me your booking confirmation?'));
      const reply = await say(created.data.session_id, 'My name is Linh.');
      assert.equal(reply.status, 200);
      assert.equal(calls.at(-1).thinking, 'minimal');
      assert.equal(calls.at(-1).maxOutputTokens, 1024);
      assert.deepEqual(calls.at(-1).data.scenario, generatedScenario);
      assert.deepEqual(
        (await api('GET', `${sessions}/${created.data.session_id}`)).data.scenario,
        generatedScenario,
      );
      assert.equal(
        (await api('GET', sessions)).data.items[0].persona,
        generatedScenario.title,
      );
    });

    await t.test('users cannot reach other accounts sessions or cards', async () => {
      const { session_id: id } = await open();
      const before = calls.length;
      for (const response of [
        await api('GET', `${sessions}/${id}`, undefined, 'B'), await api('DELETE', `${sessions}/${id}`, undefined, 'B'),
        await say(id, 'hi', {}, 'B'), await api('POST', `${sessions}/${id}/end`, undefined, 'B'),
        await api('POST', sessions, { persona: 'friend', card_ids: [otherCard] }),
        await api('POST', sessions, { persona: 'friend', deck_id: otherDeck }),
        await api('GET', `${sessions}/${randomUUID()}`),
      ]) assert.equal(response.status, 404);
      assert.equal(calls.length, before);
      // Row-level security alone also hides the row, without any WHERE on the owner.
      const seen = await database.withUser(B, c => c.query('SELECT id FROM app.roleplay_sessions'));
      assert.equal(seen.rows.length, 0);
      const deletedByOtherOwner = await database.withUser(B, c =>
        c.query('DELETE FROM app.roleplay_sessions WHERE id=$1 RETURNING id', [id]));
      assert.deepEqual(deletedByOtherOwner.rows, []);
      assert.equal((await api('GET', `${sessions}/${id}`)).status, 200);
      await assert.rejects(database.withUser(B, c => c.query(
        `INSERT INTO app.roleplay_sessions(user_id,persona,target_words,messages,expires_at) VALUES($1,'friend','[]','[]',now())`, [A])), /row-level security/);
    });

    await t.test('owners can permanently delete a session and its transcript', async () => {
      const { session_id: id } = await open();
      const before = calls.length;
      const deleted = await api('DELETE', `${sessions}/${id}`);
      assert.equal(deleted.status, 200);
      assert.deepEqual(deleted.data, { deleted: true });
      assert.equal(calls.length, before);
      assert.equal((await api('GET', `${sessions}/${id}`)).status, 404);
      assert.equal((await api('DELETE', `${sessions}/${id}`)).status, 404);
      assert.equal((await api('GET', sessions)).data.items.some(item => item.session_id === id), false);
    });

    await t.test('twelve exchanges keep context, then the report is validated and stored', async () => {
      const session = await open({ persona: 'barista', card_ids: [coffee, order] });
      const id = session.session_id;
      assert.equal(calls.at(-1).thinking, 'minimal');
      assert.equal(calls.at(-1).maxOutputTokens, 1024);
      next.push(turn('What size?', { correction: { category: 'grammar', original: 'I wants', suggestion: 'I want', explanation: 'x' } }));
      const first = await say(id, 'I wants a coffee');
      assert.equal(first.status, 200);
      assert.equal(first.data.reply.correction.suggestion, 'I want');
      next.push(turn('Ok', { correction: { category: 'grammar', original: 'not in the message', suggestion: 'x', explanation: 'x' } }));
      assert.equal((await say(id, 'give me coffee')).data.reply.correction, null);
      for (let i = 3; i <= 12; i++) assert.equal((await say(id, `message number ${i}`)).data.exchanges, i);
      const last = calls.at(-1).data;
      assert.equal(last.learner_message, 'message number 12');
      assert.equal(last.history.length, 23);
      assert.deepEqual(last.history.at(-2), { role: 'user', message: 'message number 11' });
      assert.ok(last.history.some(m => m.message === 'I wants a coffee'), 'ten exchanges back is still in context');
      assert.deepEqual(last.practice_words, ['order']);

      const ended = await api('POST', `${sessions}/${id}/end`);
      assert.equal(ended.status, 200);
      assert.equal(ended.data.status, 'completed');
      assert.equal(calls.at(-1).thinking, 'minimal');
      assert.equal(calls.at(-1).maxOutputTokens, 512);
      assert.equal(calls.at(-1).responseSchema.properties.grammar_mistakes.maxItems, 2);
      assert.equal(calls.at(-1).responseSchema.properties.natural_alternatives.maxItems, 1);
      assert.equal(calls.at(-1).data.transcript.filter(m => m.role === 'user').length, 12);
      assert.deepEqual(ended.data.report.grammar_mistakes.map(m => m.original), ['I wants']);
      assert.equal(ended.data.report.natural_alternatives.length, 1);
      assert.equal(ended.data.report.pronunciation.assessed, false);
      assert.deepEqual(ended.data.vocabulary.find(v => v.word === 'coffee'), { card_id: coffee, word: 'coffee', used_count: 2, first_used_turn: 1 });
      const count = calls.length;
      assert.deepEqual((await api('POST', `${sessions}/${id}/end`)).data, ended.data);
      assert.deepEqual((await api('GET', `${sessions}/${id}`)).data, ended.data);
      assert.equal((await say(id, 'more')).error.code, 'SESSION_COMPLETED');
      assert.equal(calls.length, count);
    });

    await t.test('ending an unused session needs no evaluation', async () => {
      const { session_id: id } = await open();
      const count = calls.length;
      const ended = (await api('POST', `${sessions}/${id}/end`)).data;
      assert.equal(ended.report, null);
      assert.equal(calls.length, count);
    });

    await t.test('provider failures and invalid replies leave the session unchanged', async () => {
      const { session_id: id } = await open();
      await say(id, 'hello');
      const before = (await api('GET', `${sessions}/${id}`)).data;
      const hang = () => new Promise(() => {});
      for (const steps of [[hang, hang], [new Error('net'), new Error('net')], ['nope', turn('')], [{ ...turn(), extra: 1 }, {}]]) {
        next.push(...steps);
        assert.equal((await say(id, 'again')).status, 503);
      }
      next.push({ ...report, grammar: { rating: 'perfect', comment: 'x' } }, { ...report, pronunciation: 'great' });
      assert.equal((await api('POST', `${sessions}/${id}/end`)).status, 503);
      assert.deepEqual((await api('GET', `${sessions}/${id}`)).data, before);
      const failedCreate = (await api('GET', sessions)).data.items.length;
      next.push(new Error('net'), new Error('net'));
      assert.equal((await api('POST', sessions, { persona: 'friend' })).status, 503);
      assert.equal((await api('GET', sessions)).data.items.length, failedCreate);
    });

    await t.test('invalid requests are rejected before reaching Gemini', async () => {
      const { session_id: id } = await open();
      const count = calls.length;
      for (const body of [{}, { persona: 'pirate' }, { persona: '__proto__' }, { persona: 'friend', level: 'D1' }, { persona: 'friend', messages: [] },
        { persona: 'friend', card_ids: 'x' }, { persona: 'friend', card_ids: ['x'] }, { persona: 'friend', card_ids: Array.from({ length: 11 }, randomUUID) },
        { persona: 'friend', card_ids: [coffee], deck_id: deck }]) assert.equal((await api('POST', sessions, body)).status, 422, JSON.stringify(body));
      for (const body of [{}, { message: ' ' }, { message: 'x'.repeat(1001) }, { message: 'a', role: 'assistant' }, { message: 'a', client_message_id: 'x' }]) {
        assert.equal((await api('POST', `${sessions}/${id}/messages`, body)).status, 422, JSON.stringify(body));
      }
      for (const body of [
        {},
        { description: ' ', level: 'A2' },
        { description: 'practice', level: 'D1' },
      ]) assert.equal((await api('POST', 'ai/roleplay/scenarios', body)).status, 422);
      for (const body of [
        { description: 'practice', scenario: { ...generatedScenario, title: '' } },
        { description: 'practice', scenario: { ...generatedScenario, extra: true } },
        { description: 'practice', scenario: { ...generatedScenario, talking_points: ['one'] } },
      ]) assert.equal((await api('POST', sessions, body)).status, 422);
      for (const query of ['?limit=0', '?limit=51', '?offset=-1', '?user_id=x']) assert.equal((await api('GET', sessions + query)).status, 422);
      assert.equal((await api('GET', `${sessions}/not-a-uuid`)).status, 422);
      assert.equal(calls.length, count);
    });

    await t.test('a retried message is answered from storage', async () => {
      const { session_id: id } = await open();
      const client_message_id = randomUUID();
      const first = await say(id, 'hello', { client_message_id });
      const count = calls.length;
      const again = await say(id, 'hello', { client_message_id });
      assert.equal(again.status, 200);
      assert.deepEqual(again.data.reply, first.data.reply);
      assert.equal(again.data.exchanges, 1);
      assert.equal((await say(id, 'different', { client_message_id })).status, 409);
      assert.equal(calls.length, count);
    });

    await t.test('expired sessions refuse messages but can still be assessed', async () => {
      const { session_id: id } = await open();
      await say(id, 'hello');
      await db.query("UPDATE app.roleplay_sessions SET expires_at=clock_timestamp()-interval '1 second' WHERE id=$1", [id]);
      assert.equal((await api('GET', `${sessions}/${id}`)).data.status, 'expired');
      const count = calls.length;
      const refused = await say(id, 'still there?');
      assert.equal(refused.status, 410);
      assert.equal(refused.error.code, 'SESSION_EXPIRED');
      assert.equal(calls.length, count);
      assert.equal((await api('POST', `${sessions}/${id}/end`)).data.status, 'completed');
    });

    await t.test('a session that expires while Gemini is answering stores nothing', async () => {
      const { session_id: id } = await open();
      next.push(async () => {
        await db.query("UPDATE app.roleplay_sessions SET expires_at=clock_timestamp()-interval '1 second' WHERE id=$1", [id]);
        return { text: JSON.stringify(turn()) };
      });
      assert.equal((await say(id, 'hello')).status, 409);
      assert.equal((await api('GET', `${sessions}/${id}`)).data.exchanges, 0);
    });

    await t.test('concurrent requests cannot overwrite each other', async () => {
      const { session_id: id } = await open();
      // Same process: one AI request per account at a time.
      let release, entered;
      const inside = new Promise(resolve => { entered = resolve; });
      next.push(() => new Promise(resolve => { release = () => resolve({ text: JSON.stringify(turn()) }); entered(); }));
      const slow = say(id, 'first');
      await inside;
      assert.equal((await say(id, 'second')).status, 429);
      release();
      assert.equal((await slow).status, 200);
      // Another process wrote during the call: the version check rejects the stale write.
      next.push(async () => {
        await db.query('UPDATE app.roleplay_sessions SET version=version+1 WHERE id=$1', [id]);
        return { text: JSON.stringify(turn()) };
      });
      assert.equal((await say(id, 'stale')).error.code, 'SESSION_CONFLICT');
      next.push(async () => {
        await db.query('UPDATE app.roleplay_sessions SET version=version+1 WHERE id=$1', [id]);
        return { text: JSON.stringify(report) };
      });
      assert.equal((await api('POST', `${sessions}/${id}/end`)).status, 409);
      // Two writers holding the same version: exactly one wins.
      const repository = module.get(RoleplayRepository);
      const { version, messages } = await repository.get(A, id);
      const results = await Promise.all([repository.append(A, id, version, messages, 30), repository.append(A, id, version, messages, 30)]);
      assert.equal(results.filter(Boolean).length, 1);
      // A concurrent end that already completed the session is returned as is.
      next.push(async () => {
        await db.query("UPDATE app.roleplay_sessions SET status='completed',version=version+1 WHERE id=$1", [id]);
        return { text: JSON.stringify(report) };
      });
      assert.equal((await api('POST', `${sessions}/${id}/end`)).data.status, 'completed');
    });

    await t.test('the exchange limit closes input but not assessment', async () => {
      const { session_id: id } = await open();
      for (let i = 0; i < MAX_EXCHANGES; i++) assert.equal((await say(id, 'go')).status, 200);
      assert.equal((await say(id, 'one more')).error.code, 'SESSION_LIMIT_REACHED');
      assert.equal((await api('POST', `${sessions}/${id}/end`)).status, 200);
    });

    await t.test('without a Gemini key sessions stay readable but cannot continue', async () => {
      const { session_id: id } = await open();
      const saved = config.ai;
      config.ai = undefined;
      try {
        assert.equal((await api('GET', `${sessions}/${id}`)).status, 200);
        assert.equal((await say(id, 'hi')).status, 503);
        assert.equal((await api('POST', sessions, { persona: 'friend' })).status, 503);
      } finally { config.ai = saved; }
    });
  } finally { await app.close(); await db.close(); }
});
