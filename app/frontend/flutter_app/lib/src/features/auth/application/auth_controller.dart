import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/token_storage.dart';
import '../../../data/sync/sync_api_client.dart';
import '../data/auth_api_client.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => SecureTokenStorage(),
);

final authApiClientProvider = Provider<AuthApiClient>(
  (_) => AuthApiClient(baseUri: ApiConfig.baseUri),
);

class AuthState {
  const AuthState({
    this.hasSeenOnboarding = false,
    this.isAuthenticated = false,
    this.isGuest = false,
    this.userId = '00000000-0000-4000-8000-000000000001',
    this.userName = 'Alex Morgan',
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
  @override
  AuthState build() => const AuthState();

  void completeOnboarding() {
    state = state.copyWith(hasSeenOnboarding: true);
  }

  Future<void> restoreSession() async {
    final stored = await ref.read(tokenStorageProvider).read();
    if (stored != null) {
      state = state.copyWith(
        hasSeenOnboarding: true,
        isAuthenticated: true,
        isGuest: false,
        userId: stored.userId,
        userName: stored.name,
        userEmail: stored.email,
      );
    }
  }

  Future<AccessSession?> getValidAccessSession() async {
    final storage = ref.read(tokenStorageProvider);
    final stored = await storage.read();
    if (stored == null) return null;
    return ref.read(authApiClientProvider).toAccessSession(stored);
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await ref.read(authApiClientProvider).login(
            email: email,
            password: password,
          );
      await ref.read(tokenStorageProvider).write(session);
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: true,
        isGuest: false,
        userId: session.userId,
        userEmail: session.email,
        userName: session.name,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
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
      final session = await ref.read(authApiClientProvider).register(
            name: name,
            email: email,
            password: password,
          );
      await ref.read(tokenStorageProvider).write(session);
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: true,
        isGuest: false,
        userId: session.userId,
        userName: session.name,
        userEmail: session.email,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(authApiClientProvider).sendPasswordReset(email);
      state = state.copyWith(isLoading: false);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  void continueAsGuest() {
    state = state.copyWith(
      hasSeenOnboarding: true,
      isAuthenticated: false,
      isGuest: true,
      clearError: true,
    );
  }

  Future<void> logout() async {
    await ref.read(tokenStorageProvider).clear();
    state = const AuthState(hasSeenOnboarding: true);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
