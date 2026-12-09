import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredAuthSession {
  const StoredAuthSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.email,
    required this.name,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final String email;
  final String name;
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

  @override
  Future<StoredAuthSession?> read() async {
    final userId = await _storage.read(key: _kUserId);
    final access = await _storage.read(key: _kAccess);
    if (userId == null || access == null) return null;
    return StoredAuthSession(
      userId: userId,
      accessToken: access,
      refreshToken: (await _storage.read(key: _kRefresh)) ?? '',
      email: (await _storage.read(key: _kEmail)) ?? '',
      name: (await _storage.read(key: _kName)) ?? 'Alex Morgan',
    );
  }

  @override
  Future<void> write(StoredAuthSession session) async {
    await _storage.write(key: _kUserId, value: session.userId);
    await _storage.write(key: _kAccess, value: session.accessToken);
    await _storage.write(key: _kRefresh, value: session.refreshToken);
    await _storage.write(key: _kEmail, value: session.email);
    await _storage.write(key: _kName, value: session.name);
  }

  @override
  Future<void> clear() async {
    await _storage.deleteAll();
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

