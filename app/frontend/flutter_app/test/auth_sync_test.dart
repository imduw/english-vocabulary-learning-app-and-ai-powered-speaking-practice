import 'dart:io';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/connectivity_provider.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/auth/data/auth_api_client.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

class FailingTokenStorage implements TokenStorage {
  @override
  Future<void> clear() async {}

  @override
  Future<StoredAuthSession?> read() async => null;

  @override
  Future<void> write(StoredAuthSession session) async {
    throw StateError('Storage unavailable');
  }
}

void main() {
  sqfliteFfiInit();

  test(
    'AuthApiClient follows Auth envelopes, paths and session lifecycle',
    () async {
      const userId = '00000000-0000-4000-8000-000000000099';
      const accessToken = 'tok_123';
      const refreshToken = 'ref_456';
      final requests = <http.Request>[];
      final mockClient = MockClient((request) async {
        requests.add(request);
        final body = request.body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path.endsWith('/login') &&
            body['password'] == 'wrong') {
          return http.Response(
            jsonEncode({
              'status': 'error',
              'data': null,
              'error': {
                'code': 'UNAUTHORIZED',
                'message': 'Authentication failed',
              },
              'metadata': {'requestId': 'request-1'},
            }),
            401,
          );
        }
        final data = switch (request.url.path) {
          '/api/v1/auth/register' when body['email'] == 'pending@lexi.app' => {
            'user': null,
            'session': null,
            'requires_email_confirmation': true,
          },
          '/api/v1/auth/register' ||
          '/api/v1/auth/login' ||
          '/api/v1/auth/refresh' => {
            'user': {'id': userId, 'email': 'test@lexi.app'},
            'session': {
              'access_token': accessToken,
              'refresh_token': refreshToken,
              'token_type': 'bearer',
              'expires_in': 3600,
            },
            'requires_email_confirmation': false,
          },
          '/api/v1/auth/forgot-password' => {
            'message': 'If an account exists for this email, password recovery instructions will be sent.',
          },
          '/api/v1/auth/logout' => null,
          _ => throw StateError('Unexpected Auth route ${request.url.path}'),
        };
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'data': data,
            'error': null,
            'metadata': {},
          }),
          200,
        );
      });

      final api = AuthApiClient(
        baseUri: Uri.parse('https://api.lexi.local'),
        client: mockClient,
      );

      final session = await api.login(
        email: 'test@lexi.app',
        password: 'secret123',
      );
      expect(session.accessToken, accessToken);
      expect(session.refreshToken, refreshToken);
      expect(session.userId, userId);
      expect(requests.last.url.path, '/api/v1/auth/login');
      expect(requests.last.headers.containsKey('authorization'), isFalse);

      final registration = await api.register(
        name: 'Local Name',
        email: 'test@lexi.app',
        password: 'secret123',
      );
      expect(registration.requiresEmailConfirmation, isFalse);
      expect(registration.session!.name, 'Local Name');
      expect(jsonDecode(requests.last.body), {
        'email': 'test@lexi.app',
        'password': 'secret123',
      });

      final pending = await api.register(
        name: 'Local Name',
        email: 'pending@lexi.app',
        password: 'secret123',
      );
      expect(pending.requiresEmailConfirmation, isTrue);
      expect(pending.session, isNull);

      final refreshed = await api.refreshToken(refreshToken);
      expect(refreshed.accessToken, accessToken);
      expect(requests.last.url.path, '/api/v1/auth/refresh');

      await api.sendPasswordReset('test@lexi.app');
      expect(requests.last.url.path, '/api/v1/auth/forgot-password');

      await api.logout(accessToken);
      expect(requests.last.url.path, '/api/v1/auth/logout');
      expect(requests.last.headers['authorization'], 'Bearer $accessToken');

      await expectLater(
        api.login(email: 'test@lexi.app', password: 'wrong'),
        throwsA(
          isA<AuthApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.code, 'code', 'UNAUTHORIZED'),
        ),
      );
    },
  );

  test(
    'AuthController restores sessions and rotates expired credentials',
    () async {
      const userId = '00000000-0000-4000-8000-000000000099';
      final storage = InMemoryTokenStorage();
      await storage.write(
        StoredAuthSession(
          userId: userId,
          accessToken: 'expired-access',
          refreshToken: 'old-refresh',
          email: 'test@lexi.app',
          name: 'Test Learner',
          expiresAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
        ),
      );
      var refreshCalls = 0;
      final api = AuthApiClient(
        baseUri: Uri.parse('https://api.lexi.local'),
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/auth/refresh');
          expect(jsonDecode(request.body), {'refresh_token': 'old-refresh'});
          refreshCalls++;
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'data': {
                'user': {'id': userId},
                'session': {
                  'access_token': 'new-access',
                  'refresh_token': 'new-refresh',
                  'token_type': 'bearer',
                  'expires_in': 3600,
                },
                'requires_email_confirmation': false,
              },
              'error': null,
              'metadata': {},
            }),
            200,
          );
        }),
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).restoreSession();
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.userId, userId);
      expect(state.userEmail, 'test@lexi.app');
      expect(state.userName, 'Test Learner');
      expect(refreshCalls, 1);
      expect((await storage.read())!.refreshToken, 'new-refresh');

      final access = await container
          .read(authControllerProvider.notifier)
          .getValidAccessSession();
      expect(access!.accessToken, 'new-access');
      expect(refreshCalls, 1);
    },
  );

  test('AuthController ends loading when browser session storage fails', () async {
    const userId = '00000000-0000-4000-8000-000000000099';
    final api = AuthApiClient(
      baseUri: Uri.parse('https://api.lexi.local'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'ok',
            'data': {
              'user': {'id': userId, 'email': 'test@lexi.app'},
              'session': {
                'access_token': 'access-token',
                'refresh_token': 'refresh-token',
                'token_type': 'bearer',
                'expires_in': 3600,
              },
            },
            'error': null,
            'metadata': {},
          }),
          200,
        ),
      ),
    );
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(FailingTokenStorage()),
        authApiClientProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(authControllerProvider.notifier)
        .login(email: 'test@lexi.app', password: 'valid-password');
    final state = container.read(authControllerProvider);

    expect(result, isFalse);
    expect(state.isLoading, isFalse);
    expect(state.isAuthenticated, isFalse);
    expect(state.errorMessage, contains('lưu phiên đăng nhập'));
  });

  test(
    'AuthController clears an expired session rejected by refresh',
    () async {
      final storage = InMemoryTokenStorage();
      await storage.write(
        StoredAuthSession(
          userId: '00000000-0000-4000-8000-000000000099',
          accessToken: 'expired-access',
          refreshToken: 'invalid-refresh',
          email: 'test@lexi.app',
          name: '',
          expiresAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
        ),
      );
      final api = AuthApiClient(
        baseUri: Uri.parse('https://api.lexi.local'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'status': 'error',
              'data': null,
              'error': {
                'code': 'UNAUTHORIZED',
                'message': 'Authentication failed',
              },
              'metadata': {},
            }),
            401,
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authApiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).restoreSession();
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(await storage.read(), isNull);
    },
  );

  test(
    'local database owner and vocabulary data follow the active account',
    () async {
      const userId = '00000000-0000-4000-8000-000000000099';
      const deckId = '00000000-0000-4000-8000-000000000101';
      const cardId = '00000000-0000-4000-8000-000000000102';
      final directory = await Directory.systemTemp.createTemp('lexi-owner-');
      final guestDb = await AppDatabase.open(
        factory: databaseFactoryFfiNoIsolate,
        path: p.join(directory.path, '$kGuestLocalOwnerId.db'),
        owner: kGuestLocalOwnerId,
      );
      final guestRepo = LearningRepository(guestDb);
      await guestRepo.create('deck', {'name': 'Guest deck'}, id: deckId);
      await guestRepo.create('card', {
        'deck_id': deckId,
        'word': 'guest-only-word',
        'meaning': 'Guest-only meaning',
      }, id: cardId);
      await guestDb.close();

      final storage = InMemoryTokenStorage();
      final databases = <AppDatabase>[];
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          learningDatabaseProvider.overrideWith((ref) async {
            final owner = ref.watch(localDatabaseOwnerProvider);
            final db = await AppDatabase.open(
              factory: databaseFactoryFfiNoIsolate,
              path: p.join(directory.path, '$owner.db'),
              owner: owner,
            );
            databases.add(db);
            return db;
          }),
        ],
      );
      final subscription = container.listen(
        vocabularyControllerProvider,
        (_, _) {},
      );

      Future<void> waitForLoad() async {
        for (var attempt = 0; attempt < 100; attempt++) {
          if (!container.read(vocabularyControllerProvider).isLoading) return;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        fail('Vocabulary failed to load for the active owner');
      }

      try {
        await waitForLoad();
        expect(
          container
              .read(vocabularyControllerProvider)
              .items
              .map((item) => item.word),
          ['guest-only-word'],
        );

        await storage.write(
          StoredAuthSession(
            userId: userId,
            accessToken: 'account-access',
            refreshToken: 'account-refresh',
            email: 'account@example.com',
            name: 'Account',
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
        );
        await container.read(authControllerProvider.notifier).restoreSession();
        expect(container.read(localDatabaseOwnerProvider), userId);
        await waitForLoad();
        expect(container.read(vocabularyControllerProvider).items, isEmpty);

        await container.read(authControllerProvider.notifier).continueAsGuest();
        expect(container.read(localDatabaseOwnerProvider), kGuestLocalOwnerId);
        await waitForLoad();
        expect(
          container
              .read(vocabularyControllerProvider)
              .items
              .map((item) => item.word),
          ['guest-only-word'],
        );
      } finally {
        subscription.close();
        container.dispose();
        for (final db in databases) {
          await db.close();
        }
        await directory.delete(recursive: true);
      }
    },
  );

  test('AuthController does not authenticate a registration awaiting email confirmation', () async {
    final storage = InMemoryTokenStorage();
    final api = AuthApiClient(
      baseUri: Uri.parse('https://api.lexi.local'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'ok',
            'data': {
              'user': null,
              'session': null,
              'requires_email_confirmation': true,
            },
            'error': null,
            'metadata': {},
          }),
          200,
        ),
      ),
    );
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        authApiClientProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(authControllerProvider.notifier)
        .register(
          name: 'Learner',
          email: 'learner@lexi.app',
          password: 'valid-passphrase',
        );
    final state = container.read(authControllerProvider);
    expect(result, isFalse);
    expect(state.isAuthenticated, isFalse);
    expect(state.userId, isEmpty);
    expect(state.errorMessage, contains('xác nhận email'));
    expect(await storage.read(), isNull);
  });

  test('logout clears local credentials even when the provider cannot revoke remotely', () async {
    const userId = '00000000-0000-4000-8000-000000000099';
    final storage = InMemoryTokenStorage();
    await storage.write(
      StoredAuthSession(
        userId: userId,
        accessToken: 'active-access',
        refreshToken: 'active-refresh',
        email: 'test@lexi.app',
        name: '',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final api = AuthApiClient(
      baseUri: Uri.parse('https://api.lexi.local'),
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/auth/logout');
        return http.Response(
          jsonEncode({
            'status': 'error',
            'data': null,
            'error': {'code': 'SERVICE_UNAVAILABLE', 'message': 'Unavailable'},
            'metadata': {},
          }),
          503,
        );
      }),
    );
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        authApiClientProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);

    final revoked = await container
        .read(authControllerProvider.notifier)
        .logout();
    final state = container.read(authControllerProvider);
    expect(revoked, isFalse);
    expect(await storage.read(), isNull);
    expect(state.isAuthenticated, isFalse);
    expect(state.errorMessage, contains('chưa xác nhận được thu hồi'));
  });

  testWidgets('Offline banner appears when connectivity is offline', (
    WidgetTester tester,
  ) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        owner: kDefaultLocalOwnerId,
      );
    });
    addTearDown(() async {
      await tester.runAsync(() => db.close());
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          learningDatabaseProvider.overrideWith((ref) async => db),
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
          isOnlineProvider.overrideWith((ref) => Stream.value(false)),
        ],
        child: const LexiApp(),
      ),
    );

    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục không cần tài khoản'));
    await tester.pumpAndSettle();

    expect(
      find.text('Chế độ Offline — Dữ liệu sẽ tự động đồng bộ khi có mạng.'),
      findsOneWidget,
    );
  });
}
