import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/token_storage.dart';
import '../../../data/sync/sync_api_client.dart';

class AuthApiException implements Exception {
  AuthApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

class AuthRegistrationResult {
  const AuthRegistrationResult({
    required this.session,
    required this.requiresEmailConfirmation,
  });

  final StoredAuthSession? session;
  final bool requiresEmailConfirmation;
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
    final data = await _post(
      '/api/v1/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    return _parseSession(data, fallbackEmail: email.trim());
  }

  Future<AuthRegistrationResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _post(
      '/api/v1/auth/register',
      body: {'email': email.trim(), 'password': password},
    );
    if (data['requires_email_confirmation'] == true) {
      if (data['user'] != null || data['session'] != null) {
        throw AuthApiException('Phản hồi đăng ký không hợp lệ.');
      }
      return const AuthRegistrationResult(
        session: null,
        requiresEmailConfirmation: true,
      );
    }
    if (data['requires_email_confirmation'] != false) {
      throw AuthApiException('Phản hồi đăng ký không hợp lệ.');
    }
    return AuthRegistrationResult(
      session: _parseSession(
        data,
        fallbackEmail: email.trim(),
        fallbackName: name.trim(),
      ),
      requiresEmailConfirmation: false,
    );
  }

  Future<StoredAuthSession> refreshToken(
    String refreshToken, {
    String fallbackEmail = '',
    String fallbackName = '',
  }) async {
    final data = await _post(
      '/api/v1/auth/refresh',
      body: {'refresh_token': refreshToken},
    );
    return _parseSession(
      data,
      fallbackEmail: fallbackEmail,
      fallbackName: fallbackName,
    );
  }

  Future<void> sendPasswordReset(String email) async {
    final data = await _post(
      '/api/v1/auth/forgot-password',
      body: {'email': email.trim()},
    );
    if (data['message'] is! String || (data['message'] as String).isEmpty) {
      throw AuthApiException('Phản hồi đặt lại mật khẩu không hợp lệ.');
    }
  }

  Future<void> logout(String accessToken) async {
    await _post('/api/v1/auth/logout', accessToken: accessToken);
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
    String fallbackName = '',
  }) {
    final rawUser = data['user'];
    final rawSession = data['session'];
    if (rawUser is! Map || rawSession is! Map) {
      throw AuthApiException('Phản hồi phiên đăng nhập không hợp lệ.');
    }
    final user = Map<String, dynamic>.from(rawUser);
    final session = Map<String, dynamic>.from(rawSession);
    final userId = user['id'];
    final access = session['access_token'];
    final refresh = session['refresh_token'];
    final tokenType = session['token_type'];
    final expiresIn = session['expires_in'];
    final email = user['email'];
    final name = user['name'];
    if (userId is! String ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(userId) ||
        access is! String ||
        access.isEmpty ||
        access.length > 16377 ||
        refresh is! String ||
        refresh.isEmpty ||
        refresh.length > 8192 ||
        tokenType != 'bearer' ||
        expiresIn is! int ||
        expiresIn < 1 ||
        expiresIn > 86400 ||
        (email != null && email is! String) ||
        (name != null && name is! String)) {
      throw AuthApiException('Phản hồi phiên đăng nhập không hợp lệ.');
    }
    return StoredAuthSession(
      userId: userId,
      accessToken: access,
      refreshToken: refresh,
      email: (email as String?) ?? fallbackEmail,
      name: (name as String?) ?? fallbackName,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
    );
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    final uri = baseUri.resolve(path);
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              if (body != null) 'Content-Type': 'application/json',
              if (accessToken != null) 'Authorization': 'Bearer $accessToken',
            },
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(timeout);

      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(response.body) as Map);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded['status'] != 'ok' ||
            decoded['error'] != null ||
            (path.endsWith('/logout') && decoded['data'] == null)) {
          if (path.endsWith('/logout') &&
              decoded['status'] == 'ok' &&
              decoded['error'] == null) {
            return const {};
          }
          throw AuthApiException('Phản hồi máy chủ không hợp lệ.');
        }
        final data = decoded['data'];
        if (data is! Map) {
          throw AuthApiException('Phản hồi máy chủ không hợp lệ.');
        }
        return Map<String, dynamic>.from(data);
      }

      final rawError = decoded['error'];
      final error = rawError is Map
          ? Map<String, dynamic>.from(rawError)
          : null;
      throw AuthApiException(
        _friendlyError(response.statusCode, error?['message']?.toString()),
        statusCode: response.statusCode,
        code: error?['code']?.toString(),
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
    } on FormatException {
      throw AuthApiException('Máy chủ trả về dữ liệu không hợp lệ.');
    } catch (_) {
      throw AuthApiException('Không thể hoàn tất yêu cầu xác thực.');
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
