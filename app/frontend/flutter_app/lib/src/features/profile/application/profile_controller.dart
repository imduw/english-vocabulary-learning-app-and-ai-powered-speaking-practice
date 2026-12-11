import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_api_client.dart';
import '../data/profile_api_client.dart';

final profileApiClientProvider = Provider<ProfileApiClient>((ref) {
  final client = ProfileApiClient(baseUri: ApiConfig.baseUri);
  ref.onDispose(client.close);
  return client;
});

class ProfileState {
  const ProfileState({
    this.displayName = 'Khách',
    this.avatarBg = AppColors.primarySoft,
    this.avatarColor = AppColors.primary,
    this.joinedLabel = 'Hành trình học từ vựng',
    this.lastSyncLabel = 'Chưa đồng bộ',
    this.timezone = 'Asia/Ho_Chi_Minh',
    this.version,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
  });

  final String displayName;
  final Color avatarBg;
  final Color avatarColor;
  final String joinedLabel;
  final String lastSyncLabel;
  final String timezone;
  final String? version;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;

  String get initial {
    final trimmed = displayName.trim();
    return trimmed.isEmpty ? 'A' : trimmed[0].toUpperCase();
  }

  ProfileState copyWith({
    String? displayName,
    Color? avatarBg,
    Color? avatarColor,
    String? lastSyncLabel,
    String? timezone,
    String? version,
    bool clearVersion = false,
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProfileState(
      displayName: displayName ?? this.displayName,
      avatarBg: avatarBg ?? this.avatarBg,
      avatarColor: avatarColor ?? this.avatarColor,
      joinedLabel: joinedLabel,
      lastSyncLabel: lastSyncLabel ?? this.lastSyncLabel,
      timezone: timezone ?? this.timezone,
      version: clearVersion ? null : (version ?? this.version),
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ProfileController extends Notifier<ProfileState> {
  int _requestGeneration = 0;
  String? _owner;

  @override
  ProfileState build() {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      final previousOwner = previous?.isAuthenticated == true
          ? previous!.userId.toLowerCase()
          : null;
      final nextOwner = next.isAuthenticated ? next.userId.toLowerCase() : null;
      if (previousOwner != nextOwner) _loadForAuth(next);
    });
    final auth = ref.read(authControllerProvider);
    _owner = auth.isAuthenticated ? auth.userId.toLowerCase() : null;
    if (auth.isAuthenticated) {
      Future<void>.microtask(() => load());
    }
    return ProfileState(displayName: _fallbackName(auth));
  }

  Future<void> load() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      _requestGeneration++;
      _owner = null;
      state = state.copyWith(
        displayName: _fallbackName(auth),
        clearVersion: true,
        isLoading: false,
        isSaving: false,
        clearError: true,
      );
      return;
    }
    await _loadForAuth(auth);
  }

  Future<void> _loadForAuth(AuthState auth) async {
    if (!auth.isAuthenticated) {
      _requestGeneration++;
      _owner = null;
      state = ProfileState(
        displayName: _fallbackName(auth),
        avatarBg: state.avatarBg,
        avatarColor: state.avatarColor,
      );
      return;
    }

    final owner = auth.userId.toLowerCase();
    _owner = owner;
    final generation = ++_requestGeneration;
    state = state.copyWith(
      displayName: _fallbackName(auth),
      clearVersion: true,
      isLoading: true,
      isSaving: false,
      clearError: true,
    );
    try {
      final session = await ref
          .read(authControllerProvider.notifier)
          .getValidAccessSession();
      if (!_isCurrent(generation, owner)) return;
      if (session == null || session.owner.toLowerCase() != owner) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Phiên đăng nhập không hợp lệ. Hãy đăng nhập lại.',
        );
        return;
      }
      final profile = await ref
          .read(profileApiClientProvider)
          .getProfile(session.accessToken);
      if (!_isCurrent(generation, owner)) return;
      if (profile.userId != owner) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Hồ sơ nhận được không thuộc tài khoản hiện tại.',
        );
        return;
      }
      state = state.copyWith(
        displayName: profile.displayName?.trim().isNotEmpty == true
            ? profile.displayName!.trim()
            : _fallbackName(ref.read(authControllerProvider)),
        timezone: profile.timezone,
        version: profile.version,
        isLoading: false,
        clearError: true,
      );
    } on ProfileApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } on AuthApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Máy chủ trả về dữ liệu hồ sơ không hợp lệ.',
      );
    }
  }

  Future<bool> updateProfile({
    required String displayName,
    required Color avatarBg,
    required Color avatarColor,
  }) async {
    final name = displayName.trim();
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        displayName: name,
        avatarBg: avatarBg,
        avatarColor: avatarColor,
        clearError: true,
      );
      return true;
    }
    final owner = auth.userId.toLowerCase();
    final baseVersion = state.version;
    if (baseVersion == null || state.isLoading || state.isSaving) {
      state = state.copyWith(
        errorMessage: 'Hồ sơ chưa sẵn sàng. Hãy tải lại rồi thử lại.',
      );
      return false;
    }

    final generation = _requestGeneration;
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final session = await ref
          .read(authControllerProvider.notifier)
          .getValidAccessSession();
      if (session == null ||
          session.owner.toLowerCase() != owner ||
          !_isCurrent(generation, owner)) {
        throw const ProfileApiException(
          'Phiên đăng nhập đã thay đổi. Hãy thử lại.',
          statusCode: 401,
        );
      }
      final profile = await ref
          .read(profileApiClientProvider)
          .updateProfile(
            accessToken: session.accessToken,
            baseVersion: baseVersion,
            displayName: name,
          );
      if (profile.userId != owner || !_isCurrent(generation, owner)) {
        throw const ProfileApiException(
          'Phiên đăng nhập đã thay đổi. Hãy tải lại hồ sơ.',
          statusCode: 401,
        );
      }
      state = state.copyWith(
        displayName: profile.displayName ?? name,
        avatarBg: avatarBg,
        avatarColor: avatarColor,
        timezone: profile.timezone,
        version: profile.version,
        isSaving: false,
        clearError: true,
      );
      return true;
    } on ProfileApiException catch (error) {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSaving: false,
          errorMessage: error.statusCode == 409
              ? 'Hồ sơ đã được cập nhật ở nơi khác. Tải lại trước khi lưu.'
              : error.message,
        );
      }
      return false;
    } on AuthApiException catch (error) {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(isSaving: false, errorMessage: error.message);
      }
      return false;
    } on FormatException {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSaving: false,
          errorMessage: 'Máy chủ trả về dữ liệu hồ sơ không hợp lệ.',
        );
      }
      return false;
    }
  }

  bool _isCurrent(int generation, String owner) {
    final auth = ref.read(authControllerProvider);
    return generation == _requestGeneration &&
        _owner == owner &&
        auth.isAuthenticated &&
        auth.userId.toLowerCase() == owner;
  }

  String _fallbackName(AuthState auth) {
    if (!auth.isAuthenticated) return 'Khách';
    if (auth.userName.trim().isNotEmpty) return auth.userName.trim();
    final email = auth.userEmail.trim();
    if (email.contains('@')) return email.split('@').first;
    return 'Người học';
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);
