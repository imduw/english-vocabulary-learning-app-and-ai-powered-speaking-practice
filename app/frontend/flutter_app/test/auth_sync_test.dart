import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/connectivity_provider.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/auth/data/auth_api_client.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

void main() {
  sqfliteFfiInit();

  test('AuthApiClient handles login success and 401/500 errors', () async {
    final mockClient = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['password'] == 'wrong') {
        return http.Response(jsonEncode({'message': 'Sai mật khẩu'}), 401);
      }
      if (body['email'] == 'server@err.com') {
        return http.Response('', 500);
      }
      return http.Response(
        jsonEncode({
          'user_id': '00000000-0000-4000-8000-000000000099',
          'access_token': 'tok_123',
          'refresh_token': 'ref_456',
          'user': {'email': body['email'], 'name': 'Test User'},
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
    expect(session.accessToken, 'tok_123');
    expect(session.userId, '00000000-0000-4000-8000-000000000099');

    expect(
      () => api.login(email: 'test@lexi.app', password: 'wrong'),
      throwsA(isA<AuthApiException>()),
    );
    expect(
      () => api.login(email: 'server@err.com', password: 'secret123'),
      throwsA(isA<AuthApiException>()),
    );
  });

  testWidgets('Offline banner appears when connectivity is offline', (
    WidgetTester tester,
  ) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.open(
        factory: databaseFactoryFfi,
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
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(
      find.text('Chế độ Offline — Dữ liệu sẽ tự động đồng bộ khi có mạng.'),
      findsOneWidget,
    );
  });
}

