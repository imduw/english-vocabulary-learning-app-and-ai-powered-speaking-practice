import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../../review/application/progress_controller.dart';
import '../../vocabulary/application/vocabulary_controller.dart';
import '../application/profile_controller.dart';

/// 16 · Profile Screen (without activity charts or daily minute goals)
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final profile = ref.watch(profileControllerProvider);
    final vocab = ref.watch(vocabularyControllerProvider);
    final progress = ref.watch(progressControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LexiAppBar(
                title: 'Hồ sơ của bạn',
                subtitle: 'Hành trình học tập của bạn',
              ),
              LexiCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 33,
                      backgroundColor: profile.avatarBg,
                      child: Text(
                        profile.initial,
                        style: AppTypography.screenTitle.copyWith(
                          color: profile.avatarColor,
                          fontSize: 24,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      profile.displayName,
                      style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(profile.joinedLabel, style: AppTypography.kicker),
                    const SizedBox(height: 12),
                    LexiButton(
                      label: 'Chỉnh sửa hồ sơ',
                      icon: Icons.edit_rounded,
                      variant: LexiButtonVariant.soft,
                      small: true,
                      onPressed:
                          profile.isLoading ||
                              profile.isSaving ||
                              (auth.isAuthenticated && profile.version == null)
                          ? null
                          : () => context.push(AppRoutes.editProfile),
                    ),
                    if (profile.isLoading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (profile.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        profile.errorMessage!,
                        style: AppTypography.kicker.copyWith(
                          color: AppColors.red,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: profile.isLoading
                            ? null
                            : () => ref
                                  .read(profileControllerProvider.notifier)
                                  .load(),
                        child: const Text('Tải lại hồ sơ'),
                      ),
                    ],
                  ],
                ),
              ),
              StatGridRow(
                items: [
                  StatItem(value: '${vocab.totalCount}', label: 'Từ vựng'),
                  const StatItem(value: '12.5h', label: 'Thời gian học'),
                  StatItem(
                    value:
                        progress.isLoading &&
                            progress.summary == null &&
                            progress.localStreak == 0
                        ? '—'
                        : '${progress.currentStreak} 🔥',
                    label: 'Ngày học liên tiếp',
                  ),
                ],
              ),
              const LexiSectionTitle(title: 'Tài khoản'),
              LexiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      auth.isAuthenticated
                          ? auth.userEmail
                          : 'Bạn đang sử dụng ứng dụng ở chế độ khách.',
                      style: AppTypography.kicker,
                    ),
                    const SizedBox(height: 12),
                    if (auth.isAuthenticated)
                      LexiButton(
                        label: 'Đăng xuất',
                        icon: Icons.logout_rounded,
                        variant: LexiButtonVariant.danger,
                        fullWidth: true,
                        onPressed: () async {
                          final confirmed = await LexiConfirmDialog.show(
                            context,
                            title: 'Đăng xuất?',
                            message: 'Phiên đăng nhập trên thiết bị này sẽ được xóa.',
                            confirmLabel: 'Đăng xuất',
                          );
                          if (!confirmed || !context.mounted) return;
                          final revoked = await ref
                              .read(authControllerProvider.notifier)
                              .logout();
                          if (!context.mounted) return;
                          context.go(AppRoutes.login);
                          if (!revoked) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Đã xóa phiên trên thiết bị, nhưng máy chủ chưa xác nhận thu hồi phiên.',
                                ),
                              ),
                            );
                          }
                        },
                      )
                    else ...[
                      LexiButton(
                        label: 'Đăng nhập tài khoản',
                        icon: Icons.login_rounded,
                        variant: LexiButtonVariant.soft,
                        fullWidth: true,
                        onPressed: () => context.go(AppRoutes.login),
                      ),
                      const SizedBox(height: 8),
                      LexiButton(
                        label: 'Đăng ký tài khoản',
                        icon: Icons.person_add_alt_1_rounded,
                        variant: LexiButtonVariant.outline,
                        fullWidth: true,
                        onPressed: () => context.push(AppRoutes.register),
                      ),
                    ],
                  ],
                ),
              ),
              LexiCard(
                onTap: () => context.push(AppRoutes.settings),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Cài đặt', style: AppTypography.sectionTitle),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Mở', style: AppTypography.link),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
