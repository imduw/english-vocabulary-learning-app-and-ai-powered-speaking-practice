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
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(AppRadius.hero),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 34,
                        backgroundColor:
                            profile.avatarBg ??
                            AppColors.of(context).primarySoft,
                        child: Text(
                          profile.initial,
                          style: AppTypography.screenTitle.copyWith(
                            color:
                                profile.avatarColor ??
                                AppColors.of(context).primary,
                            fontSize: 25,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.displayName,
                      textAlign: TextAlign.center,
                      style: AppTypography.sectionTitle.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      auth.isAuthenticated
                          ? 'Hồ sơ được liên kết với tài khoản của bạn'
                          : 'Hồ sơ khách · Dữ liệu lưu trên thiết bị',
                      textAlign: TextAlign.center,
                      style: AppTypography.kicker.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 14),
                    LexiButton(
                      label: 'Chỉnh sửa hồ sơ',
                      icon: Icons.edit_rounded,
                      variant: LexiButtonVariant.light,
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
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: profile.isLoading
                            ? null
                            : () => ref
                                  .read(profileControllerProvider.notifier)
                                  .load(),
                        child: const Text(
                          'Tải lại hồ sơ',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const LexiSectionTitle(title: 'Tiến độ học tập'),
              StatGridRow(
                items: [
                  StatItem(value: '${vocab.totalCount}', label: 'Từ vựng'),
                  StatItem(value: '${vocab.dueCount}', label: 'Đến hạn ôn'),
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
                    const LexiIconBox(icon: Icons.manage_accounts_rounded),
                    const SizedBox(height: 12),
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
                  children: [
                    const LexiIconBox(icon: Icons.tune_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Cài đặt', style: AppTypography.sectionTitle),
                          Text(
                            'Ngoại tuyến, đồng bộ và quyền ứng dụng',
                            style: AppTypography.kicker,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: AppColors.of(context).textMuted,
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
