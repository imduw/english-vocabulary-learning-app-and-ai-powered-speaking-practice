import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/data/progress/progress_api_client.dart';
import 'package:flutter_app/src/data/progress/progress_repository.dart';
import 'package:flutter_app/src/data/progress/progress_sync_worker.dart';
import 'package:flutter_app/src/data/sync/retry_policy.dart';
import 'package:flutter_app/src/data/sync/sync_api_client.dart';

const owner = '10000000-0000-4000-8000-000000000001';
const deckId = '20000000-0000-4000-8000-000000000001';
const cardId = '30000000-0000-4000-8000-000000000001';
const eventId = '50000000-0000-4000-8000-000000000001';

http.Response jsonResponse(
  int status,
  Object body, {
  Map<String, String> headers = const {},
}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json', ...headers},
);

Map<String, dynamic> envelope(Object data) => {
  'status': 'ok',
  'data': data,
  'error': null,
  'metadata': {},
};

Map<String, dynamic> summary() => {
  'timezone': 'Asia/Ho_Chi_Minh',
  'today': '2026-11-19',
  'total_cards': 1,
  'new_count': 0,
  'relearning_count': 0,
  'learning_count': 0,
  'mastered_count': 1,
  'due_today_count': 1,
  'current_streak': 2,
  'total_reviews': 1,
  'activity': [],
};

Map<String, dynamic> reviewEvent({String? userId, String sequence = '1'}) => {
  'id': eventId,
  'user_id': userId ?? owner,
  'card_id': cardId,
  'quality': 4,
  'score': null,
  'reviewed_at': '2026-11-19T00:00:00.000Z',
  'received_at': '2026-11-19T00:00:01.000Z',
  'timezone_at_review': 'Asia/Ho_Chi_Minh',
  'algorithm_version': 'sm2-v1',
  'sequence': sequence,
};

Map<String, dynamic> receipt() => {
  'event': {
    'id': eventId,
    'card_id': cardId,
    'quality': 4,
    'score': null,
    'reviewed_at': '2026-11-19T00:00:00.000Z',
    'timezone_at_review': 'Asia/Ho_Chi_Minh',
    'algorithm_version': 'sm2-v1',
  },
  'state': {
    'card_id': cardId,
    'algorithm_version': 'sm2-v1',
    'repetitions': 1,
    'interval_days': 1,
    'ease_factor': 2.5,
    'total_reviews': 1,
    'last_reviewed_at': '2026-11-19T00:00:00.000Z',
    'due_at': '2026-11-20T00:00:00.000Z',
  },
};

void main() {
  sqfliteFfiInit();

  test(
    'Progress API validates envelopes and keeps the review request replayable',
    () async {
      final requests = <http.Request>[];
      final api = ProgressApiClient(
        baseUri: Uri.parse('http://localhost:3000'),
        owner: owner,
        allowDevelopmentHttp: true,
        session: () async =>
            AccessSession(owner: owner, accessToken: 'fixture'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/progress/review')) {
            return jsonResponse(200, envelope(receipt()));
          }
          if (request.url.path.endsWith('/progress/summary')) {
            return jsonResponse(200, envelope(summary()));
          }
          if (request.url.path.endsWith('/progress/history')) {
            return jsonResponse(200, envelope([reviewEvent()]));
          }
          return jsonResponse(
            200,
            envelope({
              'events': [reviewEvent()],
              'has_more': false,
              'next_cursor': 'opaque-review-cursor',
            }),
          );
        }),
      );
      addTearDown(api.close);

      final input = {
        'id': eventId,
        'card_id': cardId,
        'quality': 4,
        'score': null,
        'reviewed_at': '2026-11-19T00:00:00.000Z',
        'timezone_at_review': 'Asia/Ho_Chi_Minh',
        'algorithm_version': 'sm2-v1',
      };
      expect(await api.submitReview(input), receipt()['state']);
      expect(requests.first.headers['authorization'], 'Bearer fixture');
      expect(jsonDecode(requests.first.body), input);
      expect((await api.getSummary())['total_reviews'], 1);
      expect((await api.getHistory()).single['id'], eventId);
      final changes = await api.getChanges(null);
      expect(changes['next_cursor'], 'opaque-review-cursor');
      expect(requests.map((request) => request.url.path), [
        '/api/v1/progress/review',
        '/api/v1/progress/summary',
        '/api/v1/progress/history',
        '/api/v1/progress/changes',
      ]);
    },
  );

  test(
    'Progress API rejects a foreign owner session without sending a request',
    () async {
      var sent = false;
      final api = ProgressApiClient(
        baseUri: Uri.parse('http://localhost:3000'),
        owner: owner,
        allowDevelopmentHttp: true,
        session: () async => AccessSession(
          owner: '10000000-0000-4000-8000-000000000002',
          accessToken: 'fixture',
        ),
        client: MockClient((_) async {
          sent = true;
          return jsonResponse(200, envelope(summary()));
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.getSummary(),
        throwsA(
          isA<SyncFailure>().having((error) => error.status, 'status', 401),
        ),
      );
      expect(sent, isFalse);
    },
  );

  test('Progress worker ACKs once, commits its separate cursor, and caches server summary/history', () async {
    final directory = await Directory.systemTemp.createTemp('progress-test-');
    final db = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(directory.path, 'progress.db'),
      owner: owner,
      clock: () => DateTime.utc(2026, 11, 19),
    );
    addTearDown(() async {
      await db.close();
      if (p.dirname(directory.absolute.path) !=
              p.normalize(Directory.systemTemp.absolute.path) ||
          !p.basename(directory.path).startsWith('progress-test-')) {
        throw StateError('Unsafe test cleanup path');
      }
      await directory.delete(recursive: true);
    });
    final learning = LearningRepository(db);
    final deck = await learning.create('deck', {
      'name': 'Progress',
    }, id: deckId);
    await learning.create('card', {
      'deck_id': deck,
      'word': 'persist',
      'meaning': 'event',
    }, id: cardId);
    await learning.recordReview(
      eventId: eventId,
      cardId: cardId,
      quality: 4,
      reviewedAt: DateTime.utc(2026, 11, 19),
      timezone: 'Asia/Ho_Chi_Minh',
    );
    final repository = ProgressRepository(db);
    final calls = <String>[];
    final api = ProgressApiClient(
      baseUri: Uri.parse('http://localhost:3000'),
      owner: owner,
      allowDevelopmentHttp: true,
      session: () async => AccessSession(owner: owner, accessToken: 'fixture'),
      client: MockClient((request) async {
        calls.add(request.url.path);
        if (request.url.path.endsWith('/progress/review')) {
          return jsonResponse(200, envelope(receipt()));
        }
        if (request.url.path.endsWith('/progress/changes')) {
          return jsonResponse(
            200,
            envelope({
              'events': [reviewEvent()],
              'has_more': false,
              'next_cursor': 'separate-progress-cursor',
            }),
          );
        }
        if (request.url.path.endsWith('/progress/summary')) {
          return jsonResponse(200, envelope(summary()));
        }
        return jsonResponse(200, envelope([reviewEvent()]));
      }),
    );
    addTearDown(api.close);
    final worker = ProgressSyncWorker(
      repository: repository,
      api: api,
      isCurrent: () => true,
      retry: RetryPolicy(random: Random(2)),
      clock: () => DateTime.utc(2026, 11, 19),
    );

    expect(await worker.run(), ProgressSyncResult.synced);
    expect(await repository.pendingCount(), 0);
    expect(await repository.changesCursor(), 'separate-progress-cursor');
    expect((await repository.cachedSummary())!['total_reviews'], 1);
    expect((await repository.cachedHistory()).single['id'], eventId);
    expect(calls.take(4), [
      '/api/v1/progress/review',
      '/api/v1/progress/changes',
      '/api/v1/progress/summary',
      '/api/v1/progress/history',
    ]);
  });

  test(
    'temporary API failure retains same event for idempotent retry',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'progress-retry-',
      );
      final db = await AppDatabase.open(
        factory: databaseFactoryFfiNoIsolate,
        path: p.join(directory.path, 'progress.db'),
        owner: owner,
        clock: () => DateTime.utc(2026, 11, 19),
      );
      addTearDown(() async {
        await db.close();
        if (p.dirname(directory.absolute.path) !=
                p.normalize(Directory.systemTemp.absolute.path) ||
            !p.basename(directory.path).startsWith('progress-retry-')) {
          throw StateError('Unsafe test cleanup path');
        }
        await directory.delete(recursive: true);
      });
      final learning = LearningRepository(db);
      await learning.create('deck', {'name': 'Retry'}, id: deckId);
      await learning.create('card', {
        'deck_id': deckId,
        'word': 'retry',
        'meaning': 'same ID',
      }, id: cardId);
      await learning.recordReview(
        eventId: eventId,
        cardId: cardId,
        quality: 4,
        reviewedAt: DateTime.utc(2026, 11, 19),
        timezone: 'Asia/Ho_Chi_Minh',
      );
      final bodies = <String>[];
      var firstAttempt = true;
      final repository = ProgressRepository(db);
      final api = ProgressApiClient(
        baseUri: Uri.parse('http://localhost:3000'),
        owner: owner,
        allowDevelopmentHttp: true,
        session: () async =>
            AccessSession(owner: owner, accessToken: 'fixture'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/progress/review')) {
            bodies.add(request.body);
            if (firstAttempt) {
              firstAttempt = false;
              return jsonResponse(
                503,
                {
                  'status': 'error',
                  'data': null,
                  'error': {'code': 'SERVICE_UNAVAILABLE'},
                },
                headers: {'retry-after': '0'},
              );
            }
            return jsonResponse(200, envelope(receipt()));
          }
          if (request.url.path.endsWith('/progress/changes')) {
            return jsonResponse(
              200,
              envelope({
                'events': [],
                'has_more': false,
                'next_cursor': 'retry-cursor',
              }),
            );
          }
          if (request.url.path.endsWith('/progress/summary')) {
            return jsonResponse(200, envelope(summary()));
          }
          return jsonResponse(200, envelope([]));
        }),
      );
      addTearDown(api.close);
      final worker = ProgressSyncWorker(
        repository: repository,
        api: api,
        isCurrent: () => true,
        retry: RetryPolicy(random: Random(1)),
        clock: () => DateTime.utc(2026, 11, 19),
      );

      expect(await worker.run(), ProgressSyncResult.deferred);
      expect(await repository.pendingCount(), 1);
      await db.sql.rawUpdate(
        'UPDATE review_events SET next_attempt_ms=0 WHERE owner=? AND id=?',
        [owner, eventId],
      );
      expect(await worker.run(), ProgressSyncResult.synced);
      expect(bodies, hasLength(2));
      expect(bodies[0], bodies[1]);
      expect(jsonDecode(bodies.first)['id'], eventId);
    },
  );
}
