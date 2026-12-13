import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_config.dart';
import '../../../core/network/auth_token_storage_factory.dart';
import '../../../core/network/token_storage.dart';
import '../../../data/sync/sync_api_client.dart';
import '../data/auth_api_client.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => createAuthTokenStorage(),
);

final authApiClientProvider = Provider<AuthApiClient>(
  (_) => AuthApiClient(baseUri: ApiConfig.baseUri),
);

class AuthState {
  const AuthState({
    this.hasSeenOnboarding = false,
    this.isAuthenticated = false,
    this.isGuest = false,
    this.userId = '',
    this.userName = '',
    this.userEmail = '',
    this.isLoading = false,
    this.errorMessage,
  });

  final bool hasSeenOnboarding;
  final bool isAuthenticated;
  final bool isGuest;
  final String userId;
  final String userName;
  final String userEmail;
  final bool isLoading;
  final String? errorMessage;

  bool get canAccessApp => isAuthenticated || isGuest;

  AuthState copyWith({
    bool? hasSeenOnboarding,
    bool? isAuthenticated,
    bool? isGuest,
    String? userId,
    String? userName,
    String? userEmail,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      hasSeenOnboarding: hasSeenOnboarding ?? this.hasSeenOnboarding,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isGuest: isGuest ?? this.isGuest,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  Future<StoredAuthSession>? _refreshInProgress;

  @override
  AuthState build() => const AuthState();

  void completeOnboarding() {
    state = state.copyWith(hasSeenOnboarding: true);
  }

  Future<void> restoreSession() async {
    state = state.copyWith(isLoading: true, clearError: true);
    StoredAuthSession? stored;
    try {
      stored = await ref.read(tokenStorageProvider).read();
      if (stored != null && !_hasUsableAccessToken(stored)) {
        stored = await _refreshSession(stored);
      }
      if (stored == null) {
        state = AuthState(hasSeenOnboarding: state.hasSeenOnboarding);
        return;
      }
      _setAuthenticated(stored);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        if (stored != null) {
          await _handleInvalidSession(stored);
        } else {
          state = AuthState(hasSeenOnboarding: state.hasSeenOnboarding);
        }
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage:
              'Không thể khôi phục phiên đăng nhập. Vui lòng thử lại.',
        );
      }
    } on FormatException {
      await ref.read(tokenStorageProvider).clear();
      state = AuthState(hasSeenOnboarding: state.hasSeenOnboarding);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể đọc phiên đăng nhập an toàn trên thiết bị.',
      );
    }
  }

  Future<AccessSession?> getValidAccessSession() async {
    StoredAuthSession? stored;
    try {
      stored = await ref.read(tokenStorageProvider).read();
    } on FormatException {
      await ref.read(tokenStorageProvider).clear();
      state = AuthState(hasSeenOnboarding: state.hasSeenOnboarding);
      return null;
    }
    if (stored == null) return null;
    if (!_hasUsableAccessToken(stored)) {
      final current = stored;
      try {
        stored = await _refreshSession(current);
      } on AuthApiException catch (error) {
        if (error.statusCode == 401) {
          await _handleInvalidSession(current);
          return null;
        }
        rethrow;
      }
    }
    _setAuthenticated(stored);
    return ref.read(authApiClientProvider).toAccessSession(stored);
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await ref
          .read(authApiClientProvider)
          .login(email: email, password: password);
      await ref.read(tokenStorageProvider).write(session);
      _setAuthenticated(session);
      return true;
    } on AuthApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Không thể lưu phiên đăng nhập tạm thời trên trình duyệt. Hãy thử lại.',
      );
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref
          .read(authApiClientProvider)
          .register(name: name, email: email, password: password);
      final session = result.session;
      if (result.requiresEmailConfirmation || session == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Hãy xác nhận email trước khi đăng nhập. Nếu địa chỉ đã có tài khoản, hãy kiểm tra hộp thư hoặc thử đăng nhập.',
        );
        return false;
      }
      await ref.read(tokenStorageProvider).write(session);
      _setAuthenticated(session);
      return true;
    } on AuthApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Không thể lưu phiên đăng nhập tạm thời trên trình duyệt. Hãy thử lại.',
      );
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(authApiClientProvider).sendPasswordReset(email);
      state = state.copyWith(isLoading: false);
      return true;
    } on AuthApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    }
  }

  Future<void> continueAsGuest() async {
    await ref.read(tokenStorageProvider).clear();
    state = state.copyWith(
      isAuthenticated: false,
      isGuest: true,
      userId: '',
      userName: '',
      userEmail: '',
      isLoading: false,
      clearError: true,
    );
  }

  Future<bool> logout() async {
    var remoteRevoked = true;
    final stored = await ref.read(tokenStorageProvider).read();
    if (stored != null) {
      try {
        final current = _hasUsableAccessToken(stored)
            ? stored
            : await _refreshSession(stored);
        await ref.read(authApiClientProvider).logout(current.accessToken);
      } on AuthApiException {
        remoteRevoked = false;
      }
    }
    await ref.read(tokenStorageProvider).clear();
    state = AuthState(
      hasSeenOnboarding: true,
      errorMessage: remoteRevoked ? null : 'Đã đăng xuất khỏi thiết bị nhưng chưa xác nhận được thu hồi phiên trên máy chủ.',
    );
    return remoteRevoked;
  }

  bool _hasUsableAccessToken(StoredAuthSession session) => session.expiresAt
      .isAfter(DateTime.now().toUtc().add(const Duration(seconds: 60)));

  Future<StoredAuthSession> _refreshSession(StoredAuthSession current) async {
    final inProgress = _refreshInProgress;
    if (inProgress != null) return inProgress;

    final refresh = _performRefresh(current);
    _refreshInProgress = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshInProgress, refresh)) {
        _refreshInProgress = null;
      }
    }
  }

  Future<StoredAuthSession> _performRefresh(StoredAuthSession current) async {
    if (current.refreshToken.isEmpty) {
      throw AuthApiException(
        'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        statusCode: 401,
      );
    }
    final refreshed = await ref
        .read(authApiClientProvider)
        .refreshToken(
          current.refreshToken,
          fallbackEmail: current.email,
          fallbackName: current.name,
        );
    if (refreshed.userId.toLowerCase() != current.userId.toLowerCase()) {
      throw AuthApiException(
        'Tài khoản của phiên làm việc đã thay đổi.',
        statusCode: 401,
      );
    }
    final latest = await ref.read(tokenStorageProvider).read();
    if (latest == null ||
        latest.userId.toLowerCase() != current.userId.toLowerCase() ||
        latest.refreshToken != current.refreshToken) {
      throw AuthApiException(
        'Phiên đăng nhập đã thay đổi. Vui lòng thử lại.',
        statusCode: 401,
      );
    }
    await ref.read(tokenStorageProvider).write(refreshed);
    return refreshed;
  }

  Future<void> _handleInvalidSession(StoredAuthSession expected) async {
    final storage = ref.read(tokenStorageProvider);
    final latest = await storage.read();
    if (latest != null &&
        (latest.userId.toLowerCase() != expected.userId.toLowerCase() ||
            latest.refreshToken != expected.refreshToken)) {
      _setAuthenticated(latest);
      return;
    }
    if (latest != null) {
      await storage.clear();
    }
    state = AuthState(hasSeenOnboarding: state.hasSeenOnboarding);
  }

  void _setAuthenticated(StoredAuthSession session) {
    state = state.copyWith(
      hasSeenOnboarding: true,
      isLoading: false,
      isAuthenticated: true,
      isGuest: false,
      userId: session.userId,
      userName: session.name,
      userEmail: session.email,
      clearError: true,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
