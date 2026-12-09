import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../vocabulary/application/vocabulary_controller.dart';
import '../application/profile_controller.dart';

/// 16 · Profile Screen (without activity charts or daily minute goals)
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileControllerProvider);
    final vocab = ref.watch(vocabularyControllerProvider);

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
                      onPressed: () => context.push(AppRoutes.editProfile),
                    ),
                  ],
                ),
              ),
              StatGridRow(
                items: [
                  StatItem(value: '${vocab.totalCount}', label: 'Từ vựng'),
                  const StatItem(value: '12.5h', label: 'Thời gian học'),
                  const StatItem(value: '5 🔥', label: 'Streak'),
                ],
              ),
              const LexiSectionTitle(title: 'Tài khoản'),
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

