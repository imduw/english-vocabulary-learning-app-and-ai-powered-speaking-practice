import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_app/src/data/sync/sync_api_client.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/profile/application/profile_controller.dart';
import 'package:flutter_app/src/features/profile/data/profile_api_client.dart';

const _userId = '00000000-0000-4000-8000-000000000099';

class _AuthenticatedAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    isAuthenticated: true,
    userId: _userId,
    userName: 'Auth Name',
    userEmail: 'auth@example.test',
  );

  @override
  Future<AccessSession?> getValidAccessSession() async =>
      AccessSession(owner: _userId, accessToken: 'access-token');
}

http.Response _success(String name, String version) => http.Response(
  jsonEncode({
    'status': 'ok',
    'data': {
      'user_id': _userId,
      'display_name': name,
      'timezone': 'Asia/Ho_Chi_Minh',
      'version': version,
    },
    'error': null,
    'metadata': {},
  }),
  200,
);

void main() {
  test(
    'authenticated profile loads and saves using the server version',
    () async {
      final requests = <http.Request>[];
      final client = ProfileApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') return _success('Remote Name', '4');
          return _success('Saved Name', '5');
        }),
      );
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedAuthController.new),
          profileApiClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);

      final profileController = container.read(
        profileControllerProvider.notifier,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(
        container.read(profileControllerProvider).displayName,
        'Remote Name',
      );
      expect(container.read(profileControllerProvider).version, '4');

      final saved = await profileController.updateProfile(
        displayName: 'Saved Name',
        avatarBg: Colors.green,
        avatarColor: Colors.white,
      );

      expect(saved, isTrue);
      expect(requests.map((request) => request.method), ['GET', 'PATCH']);
      expect(
        requests.every(
          (request) =>
              request.headers['authorization'] == 'Bearer access-token',
        ),
        isTrue,
      );
      expect(jsonDecode(requests.last.body)['base_version'], '4');
      expect(container.read(profileControllerProvider).version, '5');
      expect(
        container.read(profileControllerProvider).displayName,
        'Saved Name',
      );
    },
  );
}
