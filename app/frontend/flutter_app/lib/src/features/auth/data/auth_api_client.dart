import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/token_storage.dart';
import '../../../data/sync/sync_api_client.dart';

class AuthApiException implements Exception {
  AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthApiClient {
  AuthApiClient({
    required this.baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final Uri baseUri;
  final http.Client _client;
  final Duration timeout;

  Future<StoredAuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _post('/v1/auth/login', {
      'email': email.trim(),
      'password': password,
    });
    return _parseSession(data, fallbackEmail: email.trim());
  }

  Future<StoredAuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _post('/v1/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
    });
    return _parseSession(
      data,
      fallbackEmail: email.trim(),
      fallbackName: name.trim(),
    );
  }

  Future<StoredAuthSession> refreshToken(String refreshToken) async {
    final data = await _post('/v1/auth/refresh', {
      'refresh_token': refreshToken,
    });
    return _parseSession(data);
  }

  Future<void> sendPasswordReset(String email) async {
    await _post('/v1/auth/forgot-password', {'email': email.trim()});
  }

  AccessSession toAccessSession(StoredAuthSession session) {
    return AccessSession(
      owner: session.userId,
      accessToken: session.accessToken,
    );
  }

  StoredAuthSession _parseSession(
    Map<String, dynamic> data, {
    String fallbackEmail = '',
    String fallbackName = 'Alex Morgan',
  }) {
    final user = (data['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    final userId =
        (data['user_id'] ?? user['id'] ?? '00000000-0000-4000-8000-000000000001')
            .toString();
    final access = (data['access_token'] ?? '').toString();
    final refresh = (data['refresh_token'] ?? '').toString();
    if (access.isEmpty) {
      throw AuthApiException('Máy chủ không trả về Access Token hợp lệ.');
    }
    return StoredAuthSession(
      userId: userId,
      accessToken: access,
      refreshToken: refresh,
      email: (user['email'] ?? fallbackEmail).toString(),
      name: (user['name'] ?? fallbackName).toString(),
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = baseUri.resolve(path);
    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(timeout);

      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(response.body) as Map);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      throw AuthApiException(
        _friendlyError(response.statusCode, decoded['message']?.toString()),
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      throw AuthApiException(
        'Kết nối tới máy chủ quá thời gian chờ. Vui lòng thử lại.',
      );
    } on SocketException {
      throw AuthApiException(
        'Không thể kết nối máy chủ. Bạn có thể tiếp tục ở chế độ Offline/Guest.',
      );
    } on AuthApiException {
      rethrow;
    } catch (e) {
      throw AuthApiException('Lỗi kết nối không xác định: $e');
    }
  }

  String _friendlyError(int statusCode, String? serverMessage) {
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return serverMessage;
    }
    return switch (statusCode) {
      401 => 'Email hoặc mật khẩu không chính xác (401).',
      404 => 'Không tìm thấy tài khoản hoặc dịch vụ (404).',
      >= 500 => 'Máy chủ đang gặp sự cố ($statusCode). Vui lòng thử lại sau.',
      _ => 'Yêu cầu thất bại ($statusCode).',
    };
  }
}
