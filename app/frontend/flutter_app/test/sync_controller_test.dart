import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/core/network/connectivity_provider.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/data/sync/sync_api_client.dart';
import 'package:flutter_app/src/data/sync/sync_queue.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/profile/application/sync_controller.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

const _owner = '10000000-0000-4000-8000-000000000001';

class _AuthenticatedAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    isAuthenticated: true,
    userId: _owner,
    userName: 'Learner',
    userEmail: 'learner@example.test',
  );

  @override
  Future<AccessSession?> getValidAccessSession() async =>
      AccessSession(owner: _owner, accessToken: 'test-access-token');
}

http.Response _envelope(Map<String, dynamic> data) => http.Response(
  jsonEncode({'status': 'ok', 'data': data, 'error': null, 'metadata': {}}),
  200,
);

Future<void> _seedSyncedDeck(AppDatabase db) async {
  const deckId = '20000000-0000-4000-8000-000000000001';
  final queue = SyncQueue(db);
  final lease = (await queue.acquireLease())!;
  try {
    await queue.applyPage(lease, [
      {
        'entity_type': 'deck',
        'entity_id': deckId,
        'record': {
          'id': deckId,
          'user_id': _owner,
          'name': 'Existing deck',
          'description': null,
          'version': '1',
          'created_at': '2026-12-11T00:00:00.000Z',
          'updated_at': '2026-12-11T00:00:00.000Z',
          'deleted_at': null,
        },
      },
    ], 'initial-cursor');
  } finally {
    await queue.releaseLease(lease);
  }
}

void main() {
  sqfliteFfiInit();

  test('sync reports success only after pull commits its cursor', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
      owner: _owner,
    );
    await _seedSyncedDeck(db);
    final requestHeaders = <String>[];
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
        learningDatabaseProvider.overrideWith((_) async => db),
        syncHttpClientFactoryProvider.overrideWithValue(
          () => MockClient((request) async {
            requestHeaders.add(request.headers['authorization'] ?? '');
            expect(request.method, 'GET');
            expect(request.url.path, '/api/v1/sync/changes');
            return _envelope({
              'changes': <dynamic>[],
              'next_cursor': 'committed-cursor',
              'has_more': false,
            });
          }),
        ),
        isOnlineProvider.overrideWith((_) => const Stream<bool>.empty()),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final controller = container.read(syncControllerProvider.notifier);
    final synced = await controller.syncNow();

    expect(synced, isTrue);
    expect(requestHeaders, ['Bearer test-access-token']);
    expect(await SyncQueue(db).cursor(), 'committed-cursor');
    expect(container.read(syncControllerProvider).errorMessage, isNull);
    expect(
      container.read(syncControllerProvider).lastSyncedLabel,
      isNot('Chưa đồng bộ'),
    );
    expect(container.read(vocabularyControllerProvider).pendingSyncCount, 0);
  });

  test(
    'automatic sync uploads queued changes after reconnection and new edits',
    () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        owner: _owner,
      );
      final repository = LearningRepository(db);
      await repository.create('deck', {'name': 'Saved offline'});
      final firstSync = Completer<void>();
      final secondSync = Completer<void>();
      final secondSyncFinished = Completer<void>();
      var pushAttempts = 0;
      var pullAttempts = 0;

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
          learningDatabaseProvider.overrideWith((_) async => db),
          syncHttpClientFactoryProvider.overrideWithValue(
            () => MockClient((request) async {
              if (request.method == 'POST') {
                pushAttempts++;
                final mutation =
                    (jsonDecode(request.body) as Map<String, dynamic>)['items']
                        as List<dynamic>;
                final item = mutation.single as Map<String, dynamic>;
                final payload = item['payload'] as Map<String, dynamic>;
                return _envelope({
                  'results': [
                    {
                      'operation_id': item['operation_id'],
                      'entity_type': item['entity_type'],
                      'entity_id': item['entity_id'],
                      'record': {
                        'id': item['entity_id'],
                        'user_id': _owner,
                        'name': payload['name'],
                        'description': null,
                        'version': '1',
                        'created_at': '2026-12-11T00:00:00.000Z',
                        'updated_at': '2026-12-11T00:00:00.000Z',
                        'deleted_at': null,
                      },
                    },
                  ],
                });
              }
              pullAttempts++;
              if (pullAttempts == 1) firstSync.complete();
              if (pullAttempts == 2) secondSync.complete();
              return _envelope({
                'changes': <dynamic>[],
                'next_cursor': 'cursor-$pullAttempts',
                'has_more': false,
              });
            }),
          ),
          isOnlineProvider.overrideWith(
            (_) => Stream<bool>.fromIterable([false, true]),
          ),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      container.listen(isOnlineProvider, (_, _) {});
      container.listen(syncControllerProvider, (previous, next) {
        if (pullAttempts >= 2 &&
            previous?.isSyncing == true &&
            !next.isSyncing &&
            !secondSyncFinished.isCompleted) {
          secondSyncFinished.complete();
        }
      });
      container.read(syncControllerProvider);
      try {
        await firstSync.future.timeout(const Duration(seconds: 15));
      } on TimeoutException {
        fail(
          'Reconnect did not trigger sync; pushes=$pushAttempts, '
          'error=${container.read(syncControllerProvider).errorMessage}',
        );
      }
      expect(pushAttempts, 1);
      expect(await SyncQueue(db).length, 0);

      await repository.create('deck', {'name': 'Saved while online'});
      await container.read(vocabularyControllerProvider.notifier).load();
      try {
        await secondSync.future.timeout(const Duration(seconds: 15));
      } on TimeoutException {
        fail(
          'A new local mutation did not trigger sync; pushes=$pushAttempts, '
          'error=${container.read(syncControllerProvider).errorMessage}',
        );
      }
      await secondSyncFinished.future.timeout(const Duration(seconds: 3));

      expect(pushAttempts, 2);
      expect(await SyncQueue(db).length, 0);
    },
  );

  test(
    'network failure retains the prepared batch through backoff and replay',
    () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        clock: () => DateTime.utc(2026, 12, 12),
        owner: _owner,
      );
      await LearningRepository(db).create('deck', {'name': 'Offline deck'});
      final requestBodies = <String>[];
      var pushAttempts = 0;
      Future<http.Response> handleRequest(http.Request request) async {
        if (request.method == 'POST') {
          requestBodies.add(request.body);
          pushAttempts++;
          if (pushAttempts == 1) {
            return http.Response(
              jsonEncode({
                'status': 'error',
                'data': null,
                'error': {
                  'code': 'SERVICE_UNAVAILABLE',
                  'message': 'retry later',
                },
                'metadata': {},
              }),
              503,
            );
          }
          final item =
              (jsonDecode(request.body) as Map<String, dynamic>)['items']
                  as List<dynamic>;
          final mutation = item.single as Map<String, dynamic>;
          return _envelope({
            'results': [
              {
                'operation_id': mutation['operation_id'],
                'entity_type': mutation['entity_type'],
                'entity_id': mutation['entity_id'],
                'record': {
                  'id': mutation['entity_id'],
                  'user_id': _owner,
                  'name': 'Offline deck',
                  'description': null,
                  'version': '1',
                  'created_at': '2026-12-11T00:00:00.000Z',
                  'updated_at': '2026-12-11T00:00:00.000Z',
                  'deleted_at': null,
                },
              },
            ],
          });
        }
        return _envelope({
          'changes': <dynamic>[],
          'next_cursor': 'committed-cursor',
          'has_more': false,
        });
      }

      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
          learningDatabaseProvider.overrideWith((_) async => db),
          syncHttpClientFactoryProvider.overrideWithValue(
            () => MockClient(handleRequest),
          ),
          isOnlineProvider.overrideWith((_) => const Stream<bool>.empty()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final controller = container.read(syncControllerProvider.notifier);
      final synced = await controller.syncNow();

      expect(synced, isFalse);
      expect(await SyncQueue(db).length, 1);
      expect(container.read(vocabularyControllerProvider).pendingSyncCount, 1);
      expect(
        container.read(syncControllerProvider).errorMessage,
        contains('chờ mạng'),
      );
      expect(
        container.read(syncControllerProvider).lastSyncedLabel,
        'Chưa đồng bộ',
      );

      final deferredAttempt = await controller.syncNow();
      expect(deferredAttempt, isFalse);
      expect(pushAttempts, 1);

      await SyncQueue(db).retryNow();
      final retry = await controller.syncNow();
      expect(retry, isTrue);
      expect(pushAttempts, 2);
      expect(requestBodies[0], requestBodies[1]);
      expect(await SyncQueue(db).length, 0);
      expect(await SyncQueue(db).cursor(), 'committed-cursor');
      expect(container.read(vocabularyControllerProvider).pendingSyncCount, 0);
    },
  );
}
