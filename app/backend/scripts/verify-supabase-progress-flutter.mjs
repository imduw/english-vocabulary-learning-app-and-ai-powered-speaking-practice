import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const backendOrigin = 'http://127.0.0.1:3001';
const flutterDir = fileURLToPath(new URL('../../frontend/flutter_app/', import.meta.url));
const report = (step, status) => console.log(JSON.stringify({ step, status }));

async function request(pathname, { method = 'GET', token, body } = {}) {
  const response = await fetch(new URL(pathname, backendOrigin), {
    method,
    headers: {
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(body ? { 'content-type': 'application/json' } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
    signal: AbortSignal.timeout(20000),
  });
  return { status: response.status, envelope: await response.json().catch(() => null) };
}

function runDart(args, databasePath, token) {
  return new Promise((resolve, reject) => {
    const child = spawn(
      process.env.ComSpec ?? 'cmd.exe',
      ['/d', '/s', '/c', 'dart run tool\\progress_backend_acceptance.dart'],
      {
        cwd: flutterDir,
        windowsHide: true,
        stdio: ['ignore', 'pipe', 'ignore'],
        env: {
          ...process.env,
          CAM_PROGRESS_ACCEPTANCE_ARGS: JSON.stringify({
            mode: 'main',
            owner: args.owner,
            token,
            origin: backendOrigin,
            database: databasePath,
            deck: args.deck,
            card: args.card,
            event: args.event,
          }),
        },
      },
    );
    const lines = createInterface({ input: child.stdout });
    let result;
    lines.on('line', line => {
      try {
        result = JSON.parse(line);
      } catch {
        // The Dart command should emit one JSON result; keep stdout out of logs.
      }
    });
    child.once('error', () => reject(new Error('DART_PROCESS_FAILED')));
    child.once('close', code => {
      if (code !== 0 || !result) {
        reject(new Error('DART_ACCEPTANCE_FAILED'));
        return;
      }
      resolve(result);
    });
  });
}

let stage = 'configuration';
let token;
let fixtureDeck;
let auditEventMayRemain = false;
let auditEventCommitted = false;
let tempDirectory;
let failed = false;

try {
  const project = new URL(process.env.SUPABASE_URL ?? '');
  const email = process.env.TEST_A_EMAIL;
  const password = process.env.TEST_A_PASSWORD;
  if (
    process.env.NODE_ENV !== 'development' ||
    project.protocol !== 'https:' ||
    !project.hostname.endsWith('.supabase.co') ||
    !email?.endsWith('@example.com') ||
    !password
  ) {
    throw new Error('DEVELOPMENT_TEST_ACCOUNT_REQUIRED');
  }

  stage = 'backend_health';
  const health = await request('/health');
  assert.equal(health.status, 200);
  report(stage, 'PASS');

  stage = 'test_account_login';
  const login = await request('/api/v1/auth/login', {
    method: 'POST',
    body: { email, password },
  });
  assert.equal(login.status, 200);
  token = login.envelope?.data?.session?.access_token;
  const owner = login.envelope?.data?.user?.id;
  assert.equal(typeof token, 'string');
  assert.match(owner ?? '', /^[0-9a-f-]{36}$/i);
  report(stage, 'PASS');

  const ids = { owner, deck: randomUUID(), card: randomUUID(), event: randomUUID() };
  fixtureDeck = ids.deck;
  tempDirectory = await mkdtemp(path.join(tmpdir(), 'lexi-supabase-progress-'));
  stage = 'dart_progress_client';
  auditEventMayRemain = true;
  const result = await runDart(
    ids,
    path.join(tempDirectory, 'progress.sqlite'),
    token,
  );
  assert.equal(result.learning_status, 'synced');
  assert.equal(result.learning_outbox_after_ack, 0);
  assert.equal(result.final_progress_status, 'synced');
  assert.equal(result.local_sync_status, 'synced');
  assert.equal(result.history_contains_event, true);
  assert.equal(result.cursor_present, true);
  assert.equal(typeof result.summary_total_reviews, 'number');
  assert.ok(result.summary_total_reviews >= 1);
  auditEventCommitted = true;
  report(stage, 'PASS_learning_ACK_review_ACK_cursor_history_summary');
} catch (error) {
  failed = true;
  const status =
    error?.message === 'DEVELOPMENT_TEST_ACCOUNT_REQUIRED'
      ? 'BLOCKED_DEVELOPMENT_TEST_ACCOUNT_REQUIRED'
      : error?.code === 'ERR_ASSERTION'
        ? 'FAIL_ASSERTION'
        : 'FAIL_CHECK_BACKEND_OR_DART';
  report(stage, status);
} finally {
  if (fixtureDeck && token) {
    try {
      const current = await request(`/api/v1/decks/${fixtureDeck}`, { token });
      if (current.status === 200) {
        const deleted = await request(
          `/api/v1/decks/${fixtureDeck}?base_version=${encodeURIComponent(current.envelope.data.version)}`,
          { method: 'DELETE', token },
        );
        assert.equal(deleted.status, 200);
      } else {
        assert.equal(current.status, 404);
      }
      report('learning_fixture_cleanup', 'PASS_SOFT_DELETED');
    } catch {
      failed = true;
      report('learning_fixture_cleanup', 'FAIL_MANUAL_CLEANUP_REQUIRED');
    }
  }
  if (token) {
    try {
      const logout = await request('/api/v1/auth/logout', { method: 'POST', token });
      assert.equal(logout.status, 200);
      report('test_session_logout', 'PASS');
    } catch {
      failed = true;
      report('test_session_logout', 'FAIL_SESSION_MAY_REMAIN_ACTIVE');
    }
  }
  if (tempDirectory) {
    await rm(tempDirectory, { recursive: true, force: true });
  }
  if (auditEventCommitted) {
    report('immutable_progress_audit_event', 'RETAINED_STATS_AFFECTED');
  } else if (auditEventMayRemain) {
    report('immutable_progress_audit_event', 'MAY_HAVE_BEEN_COMMITTED');
  }
}

if (failed) process.exitCode = 1;
else report('supabase_flutter_progress_acceptance', 'PASS');
