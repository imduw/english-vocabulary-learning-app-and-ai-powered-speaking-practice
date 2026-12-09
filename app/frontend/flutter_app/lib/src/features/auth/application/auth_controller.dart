import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthState {
  const AuthState({
    this.hasSeenOnboarding = false,
    this.isAuthenticated = false,
    this.isGuest = false,
    this.userName = 'Alex Morgan',
    this.userEmail = '',
    this.isLoading = false,
    this.errorMessage,
  });

  final bool hasSeenOnboarding;
  final bool isAuthenticated;
  final bool isGuest;
  final String userName;
  final String userEmail;
  final bool isLoading;
  final String? errorMessage;

  bool get canAccessApp => isAuthenticated || isGuest;

  AuthState copyWith({
    bool? hasSeenOnboarding,
    bool? isAuthenticated,
    bool? isGuest,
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

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(
      isLoading: false,
      isAuthenticated: true,
      isGuest: false,
      userEmail: email.trim(),
      userName: email.trim().split('@').first,
    );
    return true;
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(
      isLoading: false,
      isAuthenticated: true,
      isGuest: false,
      userName: name.trim(),
      userEmail: email.trim(),
    );
    return true;
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(isLoading: false);
    return true;
  }

  void continueAsGuest() {
    state = state.copyWith(
      hasSeenOnboarding: true,
      isAuthenticated: false,
      isGuest: true,
      clearError: true,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

