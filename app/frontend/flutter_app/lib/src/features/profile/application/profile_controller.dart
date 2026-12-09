import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';

class ProfileState {
  const ProfileState({
    this.displayName = 'Alex Morgan',
    this.avatarBg = AppColors.primarySoft,
    this.avatarColor = AppColors.primary,
    this.joinedLabel = 'Bắt đầu học tiếng Anh từ tháng 12/2026',
    this.lastSyncLabel = '09/12/2026 · 10:42',
    this.isSyncing = false,
  });

  final String displayName;
  final Color avatarBg;
  final Color avatarColor;
  final String joinedLabel;
  final String lastSyncLabel;
  final bool isSyncing;

  String get initial {
    final trimmed = displayName.trim();
    return trimmed.isEmpty ? 'A' : trimmed[0].toUpperCase();
  }

  ProfileState copyWith({
    String? displayName,
    Color? avatarBg,
    Color? avatarColor,
    String? lastSyncLabel,
    bool? isSyncing,
  }) {
    return ProfileState(
      displayName: displayName ?? this.displayName,
      avatarBg: avatarBg ?? this.avatarBg,
      avatarColor: avatarColor ?? this.avatarColor,
      joinedLabel: joinedLabel,
      lastSyncLabel: lastSyncLabel ?? this.lastSyncLabel,
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }
}

class ProfileController extends Notifier<ProfileState> {
  @override
  ProfileState build() => const ProfileState();

  void updateProfile({
    required String displayName,
    required Color avatarBg,
    required Color avatarColor,
  }) {
    state = state.copyWith(
      displayName: displayName.trim(),
      avatarBg: avatarBg,
      avatarColor: avatarColor,
    );
  }

  Future<void> syncNow() async {
    state = state.copyWith(isSyncing: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    state = state.copyWith(
      isSyncing: false,
      lastSyncLabel: 'Hôm nay · $hh:$mm',
    );
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(
  ProfileController.new,
);

