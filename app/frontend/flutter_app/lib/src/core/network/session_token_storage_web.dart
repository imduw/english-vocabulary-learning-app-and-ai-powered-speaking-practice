import 'dart:convert';

import 'package:web/web.dart' as web;

import 'token_storage.dart';

class SessionTokenStorage implements TokenStorage {
  static const _key = 'lexi_lan_auth_session';

  @override
  Future<StoredAuthSession?> read() async {
    final raw = web.window.sessionStorage.getItem(_key);
    if (raw == null) return null;

    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Stored authentication session is invalid');
    }

    final userId = decoded['user_id'];
    final accessToken = decoded['access_token'];
    final refreshToken = decoded['refresh_token'];
    final email = decoded['email'];
    final name = decoded['name'];
    final expiresAtMillis = decoded['expires_at'];
    if (userId is! String ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(userId) ||
        accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        email is! String ||
        name is! String ||
        expiresAtMillis is! int) {
      throw const FormatException('Stored authentication session is invalid');
    }

    return StoredAuthSession(
      userId: userId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      email: email,
      name: name,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        expiresAtMillis,
        isUtc: true,
      ),
    );
  }

  @override
  Future<void> write(StoredAuthSession session) async {
    web.window.sessionStorage.setItem(
      _key,
      jsonEncode({
        'user_id': session.userId,
        'access_token': session.accessToken,
        'refresh_token': session.refreshToken,
        'email': session.email,
        'name': session.name,
        'expires_at': session.expiresAt.millisecondsSinceEpoch,
      }),
    );
  }

  @override
  Future<void> clear() async {
    web.window.sessionStorage.removeItem(_key);
  }
}
