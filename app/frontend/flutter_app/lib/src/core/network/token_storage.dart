import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredAuthSession {
  const StoredAuthSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.email,
    required this.name,
    required this.expiresAt,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final String email;
  final String name;
  final DateTime expiresAt;
}

abstract interface class TokenStorage {
  Future<StoredAuthSession?> read();
  Future<void> write(StoredAuthSession session);
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kUserId = 'lexi_user_id';
  static const _kAccess = 'lexi_access_token';
  static const _kRefresh = 'lexi_refresh_token';
  static const _kEmail = 'lexi_user_email';
  static const _kName = 'lexi_user_name';
  static const _kExpiresAt = 'lexi_session_expires_at';

  @override
  Future<StoredAuthSession?> read() async {
    final userId = await _storage.read(key: _kUserId);
    final access = await _storage.read(key: _kAccess);
    if (userId == null || access == null) return null;
    if (!RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(userId) ||
        access.isEmpty) {
      throw const FormatException('Stored authentication session is invalid');
    }
    final expiresAtMillis = int.tryParse(
      (await _storage.read(key: _kExpiresAt)) ?? '',
    );
    return StoredAuthSession(
      userId: userId,
      accessToken: access,
      refreshToken: (await _storage.read(key: _kRefresh)) ?? '',
      email: (await _storage.read(key: _kEmail)) ?? '',
      name: (await _storage.read(key: _kName)) ?? '',
      expiresAt: expiresAtMillis == null
          ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(expiresAtMillis, isUtc: true),
    );
  }

  @override
  Future<void> write(StoredAuthSession session) async {
    await _storage.write(key: _kUserId, value: session.userId);
    await _storage.write(key: _kAccess, value: session.accessToken);
    await _storage.write(key: _kRefresh, value: session.refreshToken);
    await _storage.write(key: _kEmail, value: session.email);
    await _storage.write(key: _kName, value: session.name);
    await _storage.write(
      key: _kExpiresAt,
      value: session.expiresAt.millisecondsSinceEpoch.toString(),
    );
  }

  @override
  Future<void> clear() async {
    for (final key in [
      _kUserId,
      _kAccess,
      _kRefresh,
      _kEmail,
      _kName,
      _kExpiresAt,
    ]) {
      await _storage.delete(key: key);
    }
  }
}

class InMemoryTokenStorage implements TokenStorage {
  StoredAuthSession? _session;

  @override
  Future<StoredAuthSession?> read() async => _session;

  @override
  Future<void> write(StoredAuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clear() async {
    _session = null;
  }
}
