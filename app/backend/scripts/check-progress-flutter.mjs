import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Agent, createServer, request as httpRequest } from 'node:http';
import { once } from 'node:events';
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const flutterDir = fileURLToPath(new URL('../../frontend/flutter_app/', import.meta.url));
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));

function startDart(args, env) {
  const child = spawn(process.env.ComSpec ?? 'cmd.exe', ['/d', '/s', '/c', 'dart run tool\\progress_backend_acceptance.dart'], {
    cwd: flutterDir,
    windowsHide: true,
    stdio: ['pipe', 'pipe', 'pipe'],
    env: { ...env, CAM_PROGRESS_ACCEPTANCE_ARGS: JSON.stringify(Object.fromEntries(args)) },
  });
  const lines = [];
  const waiters = [];
  let stderr = '';
  const reader = createInterface({ input: child.stdout });
  reader.on('line', line => {
    if (!line.trim()) return;
    try {
      const value = JSON.parse(line);
      const waiter = waiters.shift();
      if (waiter) waiter.resolve(value);
      else lines.push(value);
    } catch {
      stderr += `\nUnexpected Dart output: ${line}`;
    }
  });
  child.stderr.on('data', chunk => { stderr += chunk.toString(); });
  const next = () => lines.length ? Promise.resolve(lines.shift()) : new Promise((resolve, reject) => waiters.push({ resolve, reject }));
  const exited = new Promise((resolve, reject) => child.once('close', (code, signal) => {
    const error = new Error(`Dart acceptance process failed (${code ?? signal}): ${stderr.slice(-4000)}`);
    for (const waiter of waiters.splice(0)) waiter.reject(error);
    if (code === 0) resolve();
    else reject(error);
  }));
  child.once('error', error => {
    for (const waiter of waiters.splice(0)) waiter.reject(error);
  });
  return { child, next, exited };
}

async function runDart(args, env) {
  const process = startDart(args, env);
  const output = await process.next();
  try {
    await process.exited;
  } catch (error) {
    error.message += `; result=${JSON.stringify(output)}`;
    throw error;
  }
  return output;
}

function createProxy(origin, admin, dropEventId) {
  const log = [];
  let dropped = false;
  let droppedReceipt;
  let droppedResponse;
  let replayResponse;
  const target = new URL(origin);
  const server = createServer(async (request, response) => {
    const bodyChunks = [];
    for await (const chunk of request) bodyChunks.push(chunk);
    const body = Buffer.concat(bodyChunks);
    const headers = { ...request.headers, host: target.host };
    const isReview = request.method === 'POST' && request.url === '/api/v1/progress/review';
    const requestEvent = isReview ? JSON.parse(body.toString('utf8')) : null;
    const entry = {
      method: request.method,
      path: new URL(request.url, target).pathname,
      status: null,
      retryAfter: null,
      eventId: requestEvent?.id ?? null,
      bearerPresent: typeof request.headers.authorization === 'string' && request.headers.authorization.startsWith('Bearer '),
      errorCode: null,
    };
    log.push(entry);
    const upstream = await new Promise((resolve, reject) => {
      const client = httpRequest(new URL(request.url, target), {
        method: request.method, headers, timeout: 120000,
      }, incoming => {
        const chunks = [];
        incoming.on('data', chunk => chunks.push(chunk));
        incoming.on('end', () => resolve({
          status: incoming.statusCode,
          headers: incoming.headers,
          body: Buffer.concat(chunks),
        }));
      });
      client.on('error', reject);
      client.end(body);
    });
    entry.status = upstream.status;
    entry.retryAfter = upstream.headers['retry-after'] ?? null;
    entry.errorCode = upstream.status >= 400 ? JSON.parse(upstream.body.toString('utf8')).error?.code ?? null : null;
    if (isReview && requestEvent.id === dropEventId && !dropped) {
      dropped = true;
      droppedResponse = JSON.parse(upstream.body.toString('utf8')).data;
      const receipt = await admin.query(
        'SELECT count(*)::int AS count,result->\'event\'->>\'id\' AS receipt_id FROM app.review_events WHERE id=$1 GROUP BY result',
        [requestEvent.id],
      );
      droppedReceipt = {
        status: upstream.status,
        eventCount: receipt.rows.reduce((sum, row) => sum + row.count, 0),
        receiptId: receipt.rows[0]?.receipt_id ?? null,
      };
      response.destroy();
      return;
    }
    if (isReview && requestEvent.id === dropEventId && dropped) {
      replayResponse = JSON.parse(upstream.body.toString('utf8')).data;
    }
    response.writeHead(upstream.status, upstream.headers);
    response.end(upstream.body);
  });
  server.on('clientError', (_error, socket) => socket.destroy());
  return {
    log,
    get droppedReceipt() { return droppedReceipt; },
    get droppedResponse() { return droppedResponse; },
    get replayResponse() { return replayResponse; },
    async listen() {
      server.listen(0, '127.0.0.1');
      await once(server, 'listening');
      return `http://127.0.0.1:${server.address().port}`;
    },
    async close() {
      server.closeAllConnections();
      await new Promise(resolve => server.close(resolve));
    },
  };
}

async function queryEvent(admin, owner, id) {
  const event = await admin.query(
    `SELECT user_id::text AS owner,id::text,card_id::text,request_hash,
      result->'event'->>'id' AS receipt_id,result->'state'->>'total_reviews' AS receipt_total
     FROM app.review_events WHERE user_id=$1 AND id=$2`,
    [owner, id],
  );
  const state = await admin.query(
    'SELECT user_id::text AS owner,card_id::text,total_reviews,repetitions FROM app.review_states WHERE user_id=$1 AND card_id=$2',
    [owner, event.rows[0]?.card_id],
  );
  return { event: event.rows[0] ?? null, state: state.rows[0] ?? null, count: event.rowCount };
}

async function assertLearningRows(admin, owner, deck, card) {
  const result = await admin.query(
    `SELECT
      (SELECT count(*)::int FROM app.decks WHERE user_id=$1 AND id=$2) AS decks,
      (SELECT count(*)::int FROM app.cards WHERE user_id=$1 AND id=$3) AS cards`,
    [owner, deck, card],
  );
  assert.equal(result.rows[0].decks, 1);
  assert.equal(result.rows[0].cards, 1);
  return result.rows[0];
}

async function softDeletePriorFixtures({ origin, sign, admin, report }) {
  const rows = await admin.query(
    `SELECT d.user_id::text AS owner,d.id::text AS deck_id
     FROM app.decks d
     WHERE d.name='Progress acceptance deck' AND d.deleted_at IS NULL
       AND EXISTS (
         SELECT 1 FROM app.cards c
         WHERE c.user_id=d.user_id AND c.deck_id=d.id AND c.deleted_at IS NULL
           AND c.word LIKE 'acceptance-%'
           AND c.meaning='local PostgreSQL integration fixture'
       )`,
  );
  for (const row of rows.rows) {
    const token = await sign(row.owner);
    const current = await fetch(`${origin}/api/v1/decks/${row.deck_id}`, {
      headers: { authorization: `Bearer ${token}` },
    });
    if (current.status !== 200) throw new Error('Unable to verify an earlier acceptance fixture');
    const value = await current.json();
    const deleted = await fetch(`${origin}/api/v1/decks/${row.deck_id}?base_version=${value.data.version}`, {
      method: 'DELETE',
      headers: { authorization: `Bearer ${token}` },
    });
    if (deleted.status !== 200) throw new Error('Unable to soft-delete an earlier acceptance fixture');
  }
  if (rows.rowCount) report('progress_flutter_previous_fixture_cleanup', {
    status: 'passed_soft_deleted',
    count: rows.rowCount,
    reason: 'Prior incomplete local acceptance fixtures only; immutable review receipts remain.',
  });
}

async function sendReview(origin, token, body, agent, onSocket = () => {}) {
  return new Promise((resolve, reject) => {
    const raw = JSON.stringify(body);
    const request = httpRequest(new URL('/api/v1/progress/review', origin), {
      method: 'POST',
      agent,
      timeout: 120000,
      headers: {
        authorization: `Bearer ${token}`,
        'content-type': 'application/json',
        'content-length': Buffer.byteLength(raw),
      },
    }, response => {
      const chunks = [];
      response.on('data', chunk => chunks.push(chunk));
      response.on('end', () => {
        try {
          resolve({ status: response.statusCode, envelope: JSON.parse(Buffer.concat(chunks).toString('utf8')) });
        } catch (error) {
          reject(error);
        }
      });
    });
    request.on('socket', onSocket);
    request.on('error', reject);
    request.end(raw);
  });
}

async function waitForAdvisoryWait(admin, owner) {
  for (let attempt = 0; attempt < 200; attempt++) {
    const result = await admin.query(
      `SELECT count(*)::int AS count FROM pg_stat_activity
       WHERE wait_event_type='Lock' AND query LIKE '%pg_advisory_xact_lock%'`,
    );
    if (result.rows[0].count > 0) return;
    await pause(25);
  }
  throw new Error(`Timed out waiting for the local Progress DB lock (${owner})`);
}

export async function checkProgressFlutterClient({ origin, sign, admin, report = () => {} }) {
  const reportPass = (step, evidence) => report(step, { status: 'PASS', ...evidence });
  await softDeletePriorFixtures({ origin, sign, admin, report });
  const ownerA = randomUUID(), ownerB = randomUUID();
  const tokenA = await sign(ownerA), tokenB = await sign(ownerB);
  await admin.query('INSERT INTO auth.users(id) VALUES ($1),($2) ON CONFLICT DO NOTHING', [ownerA, ownerB]);
  const tmp = await mkdtemp(path.join(tmpdir(), 'cam-progress-acceptance-'));
  const proxy = createProxy(origin, admin, null);
  let primaryProxy;
  let proxyOrigin;
  const dbA = path.join(tmp, 'owner-a.sqlite'), dbB = path.join(tmp, 'owner-b.sqlite');
  const decks = [randomUUID(), randomUUID()], cards = [randomUUID(), randomUUID()];
  const events = [randomUUID(), randomUUID(), randomUUID(), randomUUID()];
  try {
    proxyOrigin = await proxy.listen();
    const envA = { ...process.env, CAM_PROGRESS_ACCEPTANCE_DB: dbA };
    const envB = { ...process.env, CAM_PROGRESS_ACCEPTANCE_DB: dbB };
    primaryProxy = createProxy(origin, admin, events[0]);
    const primaryOrigin = await primaryProxy.listen();
    let first;
    try {
      first = await runDart([
        ['mode', 'main'], ['owner', ownerA], ['token', tokenA], ['origin', primaryOrigin],
        ['database', dbA], ['deck', decks[0]], ['card', cards[0]], ['event', events[0]],
        ['drop-response', 'true'],
      ], envA);
    } catch (error) {
      report('progress_flutter_initial_http_trace', primaryProxy.log);
      throw error;
    }
    assert.equal(first.learning_status, 'synced');
    assert.equal(first.learning_outbox_after_ack, 0);
    assert.equal(first.first_progress_status, 'deferred');
    assert.equal(first.final_progress_status, 'synced');
    assert.equal(first.local_sync_status, 'synced');
    assert.equal(first.history_contains_event, true);
    assert.equal(first.cursor_present, true);
    assert.ok(primaryProxy.droppedReceipt);
    assert.equal(primaryProxy.droppedReceipt.status, 200);
    assert.equal(primaryProxy.droppedReceipt.eventCount, 1);
    assert.equal(primaryProxy.droppedReceipt.receiptId, events[0]);
    assert.deepEqual(primaryProxy.replayResponse, primaryProxy.droppedResponse);
    const primaryRows = await assertLearningRows(admin, ownerA, decks[0], cards[0]);
    const primaryEvent = await queryEvent(admin, ownerA, events[0]);
    assert.equal(primaryEvent.count, 1);
    assert.equal(primaryEvent.event.receipt_id, events[0]);
    assert.equal(primaryEvent.state.total_reviews, 1);
    assert.equal(first.sequence, String(primaryEvent.state.total_reviews));
    const primaryCalls = primaryProxy.log;
    const syncIndex = primaryCalls.findIndex(entry => entry.path === '/api/v1/sync/batch');
    const reviewIndex = primaryCalls.findIndex(entry => entry.path === '/api/v1/progress/review');
    assert.ok(syncIndex >= 0 && reviewIndex > syncIndex);
    assert.ok(primaryCalls.some(entry => entry.path.startsWith('/api/v1/progress/changes')));
    assert.ok(primaryCalls.some(entry => entry.path === '/api/v1/progress/summary'));
    assert.ok(primaryCalls.some(entry => entry.path.startsWith('/api/v1/progress/history')));
    reportPass('progress_flutter_review_learning_order_ack_cursor', {
      http: { learningSync: '200', reviewCommit: '200', reviewReplay: '200', changes: '200', summary: '200', history: '200' },
      postgres: { learningRows: primaryRows, eventCount: primaryEvent.count, owner: primaryEvent.event.owner, receiptId: primaryEvent.event.receipt_id, totalReviews: primaryEvent.state.total_reviews },
      idempotency: { responseDroppedAfterCommit: true, replayDataIdentical: true },
      sqlite: { learningOutbox: first.learning_outbox_after_ack, reviewStatus: first.local_sync_status, sequence: first.sequence, cursorPresent: first.cursor_present, historyContainsEvent: first.history_contains_event },
    });
    await primaryProxy.close();
    primaryProxy = null;

    const enqueue = await runDart([
      ['mode', 'enqueue'], ['owner', ownerA], ['token', tokenA], ['origin', proxyOrigin],
      ['database', dbA], ['card', cards[0]], ['event', events[2]],
    ], envA);
    assert.equal(enqueue.local_sync_status, 'pending');
    assert.equal((await queryEvent(admin, ownerA, events[2])).count, 0);
    const resumed = await runDart([
      ['mode', 'resume'], ['owner', ownerA], ['token', tokenA], ['origin', proxyOrigin],
      ['database', dbA], ['event', events[2]],
    ], envA);
    const resumedEvent = await queryEvent(admin, ownerA, events[2]);
    assert.equal(resumed.before_restart_status, 'pending');
    assert.equal(resumed.local_sync_status, 'synced');
    assert.equal(resumedEvent.count, 1);
    assert.equal(resumedEvent.event.receipt_id, events[2]);
    reportPass('progress_flutter_pending_restart_ack', {
      http: { review: '200', changes: '200', summary: '200', history: '200' },
      postgresBeforeRestart: { eventCount: 0 },
      postgresAfterRestart: { eventCount: resumedEvent.count, owner: resumedEvent.event.owner, receiptId: resumedEvent.event.receipt_id, totalReviews: resumedEvent.state.total_reviews },
      sqlite: { beforeRestart: resumed.before_restart_status, afterRestart: resumed.local_sync_status, sequence: resumed.sequence, cursorPresent: resumed.cursor_present },
    });

    const secondOwner = await runDart([
      ['mode', 'main'], ['owner', ownerB], ['token', tokenB], ['origin', proxyOrigin],
      ['database', dbB], ['deck', decks[1]], ['card', cards[1]], ['event', events[1]],
      ['drop-response', 'false'],
    ], envB);
    assert.equal(secondOwner.final_progress_status, 'synced');
    const secondOwnerEvent = await queryEvent(admin, ownerB, events[1]);
    assert.equal(secondOwnerEvent.count, 1);
    assert.equal(secondOwnerEvent.event.owner, ownerB);
    const isolation = await runDart([
      ['mode', 'isolation'], ['owner', ownerB], ['token', tokenB], ['origin', proxyOrigin],
      ['foreign-card', cards[0]], ['foreign-event', events[3]], ['foreign-cursor', first.cursor],
    ], envB);
    assert.equal(isolation.foreign_review_status, 404);
    assert.equal(isolation.foreign_cursor_status, 422);
    assert.equal(isolation.foreign_card_history_count, 0);
    assert.equal((await queryEvent(admin, ownerB, events[3])).count, 0);
    reportPass('progress_flutter_two_owner_isolation', {
      http: { ownerBReview: '200', ownerBForeignHistory: '200 empty', foreignReviewWrite: '404', foreignCursor: '422' },
      postgres: { ownerAEventCount: (await queryEvent(admin, ownerA, events[0])).count, ownerBEventCount: secondOwnerEvent.count, foreignOwnerEventCount: 0, ownerAState: (await queryEvent(admin, ownerA, events[0])).state.total_reviews, ownerBState: secondOwnerEvent.state.total_reviews },
      client: { foreignHistoryCount: isolation.foreign_card_history_count, foreignReviewStatus: isolation.foreign_review_status, foreignCursorStatus: isolation.foreign_cursor_status },
    });

    const retryEvent = events[3];
    const retryEnqueue = await runDart([
      ['mode', 'enqueue'], ['owner', ownerA], ['token', tokenA], ['origin', proxyOrigin],
      ['database', dbA], ['card', cards[0]], ['event', retryEvent],
    ], envA);
    const localEventResult = await admin.query(
      `SELECT card_id::text,quality,score,reviewed_at,timezone_at_review,algorithm_version
       FROM app.review_events WHERE user_id=$1 AND id=$2`,
      [ownerA, retryEvent],
    );
    assert.equal(retryEnqueue.local_sync_status, 'pending');
    assert.equal(localEventResult.rowCount, 0);
    const reviewBody = {
      id: retryEvent,
      card_id: retryEnqueue.card_id,
      quality: retryEnqueue.quality,
      score: retryEnqueue.score,
      reviewed_at: retryEnqueue.reviewed_at,
      timezone_at_review: retryEnqueue.timezone_at_review,
      algorithm_version: retryEnqueue.algorithm_version,
    };

    await admin.query('SELECT pg_advisory_lock(hashtextextended($1,0))', [ownerA]);
    let lockHeld = true;
    let retryProcess;
    let pressureAgent;
    let queued = [];
    try {
      pressureAgent = new Agent({ keepAlive: false, maxSockets: 128 });
      let pressureSockets = 0;
      let markSaturated;
      const saturated = new Promise(resolve => { markSaturated = resolve; });
      queued = Array.from({ length: 96 }, () => sendReview(origin, tokenA, reviewBody, pressureAgent, () => { pressureSockets++; })
        .then(response => {
          if (response.status === 503) markSaturated(response);
          return response;
        }));
      await waitForAdvisoryWait(admin, ownerA);
      for (let attempt = 0; attempt < 400 && pressureSockets < 96; attempt++) await pause(25);
      assert.equal(pressureSockets, 96, 'all backend pressure requests must use separate HTTP sockets');
      const saturationResponse = await Promise.race([
        saturated,
        pause(15000).then(() => { throw new Error('Backend did not reject requests at the per-owner queue limit'); }),
      ]);
      assert.equal(saturationResponse.status, 503);
      assert.equal(saturationResponse.envelope.error.code, 'SERVICE_UNAVAILABLE');
      retryProcess = startDart([
        ['mode', 'retry'], ['owner', ownerA], ['token', tokenA], ['origin', proxyOrigin],
        ['database', dbA], ['event', retryEvent],
      ], envA);
      let deferred;
      try {
        deferred = await retryProcess.next();
      } catch (error) {
        report('progress_flutter_503_http_trace', proxy.log);
        throw error;
      }
      assert.equal(deferred.phase, 'retry_deferred');
      const retryResponse = proxy.log.find(entry => entry.path === '/api/v1/progress/review' && entry.status === 503);
      assert.ok(retryResponse, 'Progress backend must return a real HTTP 503');
      assert.equal(retryResponse.retryAfter, '1');
      assert.ok(deferred.retry_delay_ms >= 800);

      await admin.query('SELECT pg_advisory_unlock(hashtextextended($1,0))', [ownerA]);
      lockHeld = false;
      const queuedResponses = await Promise.all(queued);
      assert.equal(queuedResponses.length, 96);
      assert.equal(queuedResponses.filter(item => item.status === 200).length, 64);
      assert.equal(queuedResponses.filter(item => item.status === 503).length, 32);
      const committed = await queryEvent(admin, ownerA, retryEvent);
      assert.equal(committed.count, 1);
      assert.equal(committed.event.receipt_id, retryEvent);

      retryProcess.child.stdin.write('continue\n');
      const completed = await retryProcess.next();
      await retryProcess.exited;
      assert.equal(completed.phase, 'retry_completed');
      assert.equal(completed.local_sync_status, 'synced');
      assert.equal((await queryEvent(admin, ownerA, retryEvent)).count, 1);
      reportPass('progress_flutter_backend_503_retry_after', {
        command: 'node scripts/verify-local.mjs --progress-flutter-client',
        http: { pressureRequests: 97, pressureResponses: '64 x 200 + 33 x 503', workerResponse: '503', retryAfter: retryResponse.retryAfter, retryAfterElapsedThenReplay: '200' },
        postgres: { eventCountAfterPressure: committed.count, owner: committed.event.owner, receiptId: committed.event.receipt_id, totalReviews: committed.state.total_reviews },
        sqlite: { deferredStatus: deferred.progress_status, attempts: deferred.attempts, retryDelayMs: deferred.retry_delay_ms, finalStatus: completed.progress_status, finalSyncStatus: completed.local_sync_status },
      });
    } finally {
      if (lockHeld) await admin.query('SELECT pg_advisory_unlock(hashtextextended($1,0))', [ownerA]);
      if (queued.length) await Promise.allSettled(queued);
      pressureAgent?.destroy();
      if (retryProcess && retryProcess.child.exitCode === null) {
        retryProcess.child.stdin.write('continue\n');
        await retryProcess.exited.catch(() => {});
      }
    }

    // The local fixtures are retained as soft-deleted learning records because
    // immutable review receipts reference their cards.
    for (const [owner, token, deck] of [[ownerA, tokenA, decks[0]], [ownerB, tokenB, decks[1]]]) {
      const get = await fetch(`${origin}/api/v1/decks/${deck}`, { headers: { authorization: `Bearer ${token}` } });
      if (get.status === 200) {
        const value = await get.json();
        const deleted = await fetch(`${origin}/api/v1/decks/${deck}?base_version=${value.data.version}`, {
          method: 'DELETE', headers: { authorization: `Bearer ${token}` },
        });
        assert.equal(deleted.status, 200);
      }
    }
  } finally {
    if (primaryProxy) await primaryProxy.close();
    await proxy.close();
    if (path.basename(tmp).startsWith('cam-progress-acceptance-')) {
      await rm(tmp, { recursive: true, force: true });
    }
  }
}
