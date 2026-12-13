import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_app/src/features/profile/data/profile_api_client.dart';

const _userId = '00000000-0000-4000-8000-000000000099';

Map<String, dynamic> _profile({
  String userId = _userId,
  String? displayName = 'Linh Nguyen',
  String timezone = 'Asia/Ho_Chi_Minh',
  String version = '2',
}) => {
  'user_id': userId,
  'display_name': displayName,
  'timezone': timezone,
  'version': version,
};

http.Response _success(Map<String, dynamic> data) => http.Response(
  jsonEncode({'status': 'ok', 'data': data, 'error': null, 'metadata': {}}),
  200,
);

void main() {
  test(
    'GET profile sends bearer token and parses nullable profile fields',
    () async {
      late http.Request request;
      final client = ProfileApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        client: MockClient((incoming) async {
          request = incoming;
          return _success(_profile(displayName: null));
        }),
      );

      final profile = await client.getProfile('access-token');

      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/user/profile');
      expect(request.headers['authorization'], 'Bearer access-token');
      expect(profile.userId, _userId);
      expect(profile.displayName, isNull);
      expect(profile.version, '2');
    },
  );

  test(
    'PATCH profile sends allowed fields and parses returned version',
    () async {
      late http.Request request;
      final client = ProfileApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        client: MockClient((incoming) async {
          request = incoming;
          return _success(_profile(version: '3'));
        }),
      );

      final profile = await client.updateProfile(
        accessToken: 'access-token',
        baseVersion: '2',
        displayName: '  Linh Nguyen  ',
      );

      expect(request.method, 'PATCH');
      expect(request.headers['authorization'], 'Bearer access-token');
      expect(jsonDecode(request.body), {
        'base_version': '2',
        'display_name': 'Linh Nguyen',
      });
      expect(profile.version, '3');
    },
  );

  test('PATCH exposes stale version conflict', () async {
    final client = ProfileApiClient(
      baseUri: Uri.parse('https://api.lexi.test'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'error',
            'data': null,
            'error': {
              'code': 'CONFLICT',
              'message': 'Profile version has changed; fetch it again',
            },
            'metadata': {},
          }),
          409,
        ),
      ),
    );

    await expectLater(
      client.updateProfile(
        accessToken: 'access-token',
        baseVersion: '2',
        displayName: 'Linh Nguyen',
      ),
      throwsA(
        isA<ProfileApiException>()
            .having((error) => error.statusCode, 'statusCode', 409)
            .having((error) => error.code, 'code', 'CONFLICT'),
      ),
    );
  });

  test('rejects malformed profile envelope and unsafe API origins', () async {
    final client = ProfileApiClient(
      baseUri: Uri.parse('https://api.lexi.test'),
      client: MockClient((_) async => _success(_profile(version: '0'))),
    );
    await expectLater(client.getProfile('access-token'), throwsFormatException);

    expect(
      () => ProfileApiClient(baseUri: Uri.parse('http://api.lexi.test')),
      throwsArgumentError,
    );
  });
}
