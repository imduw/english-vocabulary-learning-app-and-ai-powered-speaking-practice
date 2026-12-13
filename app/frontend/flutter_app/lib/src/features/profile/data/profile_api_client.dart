import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ProfileApiException implements Exception {
  const ProfileApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

class RemoteProfile {
  const RemoteProfile({
    required this.userId,
    required this.displayName,
    required this.timezone,
    required this.version,
  });

  final String userId;
  final String? displayName;
  final String timezone;
  final String version;
}

class ProfileApiClient {
  ProfileApiClient({
    required this.baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null {
    final local = {
      'localhost',
      '127.0.0.1',
      '::1',
      '[::1]',
      '10.0.2.2',
    }.contains(baseUri.host);
    if (baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        !['', '/'].contains(baseUri.path) ||
        (baseUri.scheme != 'https' && !(local && baseUri.scheme == 'http'))) {
      throw ArgumentError('Trusted HTTPS API origin required');
    }
  }

  final Uri baseUri;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;

  Future<RemoteProfile> getProfile(String accessToken) =>
      _request('GET', accessToken);

  Future<RemoteProfile> updateProfile({
    required String accessToken,
    required String baseVersion,
    required String displayName,
  }) => _request(
    'PATCH',
    accessToken,
    body: {'base_version': baseVersion, 'display_name': displayName.trim()},
  );

  Future<RemoteProfile> _request(
    String method,
    String accessToken, {
    Map<String, dynamic>? body,
  }) async {
    if (accessToken.isEmpty) {
      throw const ProfileApiException(
        'Đăng nhập để truy cập hồ sơ.',
        statusCode: 401,
      );
    }
    try {
      final response = await _client
          .send(
            http.Request(method, baseUri.resolve('/api/v1/user/profile'))
              ..headers.addAll({
                'Accept': 'application/json',
                'Authorization': 'Bearer $accessToken',
                if (body != null) 'Content-Type': 'application/json',
              })
              ..body = body == null ? '' : jsonEncode(body),
          )
          .timeout(timeout);
      final bytes = await response.stream.toBytes().timeout(timeout);
      if (bytes.length > 256 * 1024) {
        throw const FormatException('Profile response too large');
      }
      final root = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(bytes)) as Map,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = root['error'];
        throw ProfileApiException(
          error is Map && error['message'] is String
              ? error['message'] as String
              : 'Không thể cập nhật hồ sơ.',
          statusCode: response.statusCode,
          code: error is Map && error['code'] is String
              ? error['code'] as String
              : null,
        );
      }
      if (root['status'] != 'ok' || root['error'] != null) {
        throw const FormatException('Invalid profile response envelope');
      }
      final data = Map<String, dynamic>.from(root['data'] as Map);
      final userId = data['user_id'];
      final displayName = data['display_name'];
      final timezone = data['timezone'];
      final version = data['version'];
      if (userId is! String ||
          !RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
          ).hasMatch(userId) ||
          (displayName != null && displayName is! String) ||
          timezone is! String ||
          version is! String ||
          !RegExp(r'^[1-9]\d{0,18}$').hasMatch(version) ||
          BigInt.parse(version) > BigInt.parse('9223372036854775807')) {
        throw const FormatException('Invalid profile response');
      }
      return RemoteProfile(
        userId: userId.toLowerCase(),
        displayName: displayName as String?,
        timezone: timezone,
        version: version,
      );
    } on ProfileApiException {
      rethrow;
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Invalid profile response shape');
    } on TimeoutException {
      throw const ProfileApiException(
        'Kết nối máy chủ hồ sơ đã hết thời gian.',
      );
    } on http.ClientException {
      throw const ProfileApiException('Không thể kết nối máy chủ hồ sơ.');
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
