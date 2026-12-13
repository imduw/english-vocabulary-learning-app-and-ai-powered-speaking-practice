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

/// 04 · Home Screen
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final vocab = ref.watch(vocabularyControllerProvider);
    final progress = ref.watch(progressControllerProvider);
    final firstName = auth.userName.trim().isEmpty
        ? 'bạn'
        : auth.userName.trim().split(' ').first;
    final initial = firstName[0].toUpperCase();
    final recentWord = vocab.items.isNotEmpty ? vocab.items.first : null;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Chào buổi sáng, $firstName 👋',
                subtitle: 'Bạn đã sẵn sàng học thêm hôm nay chưa?',
                trailing: GestureDetector(
                  onTap: () => context.go(AppRoutes.profile),
                  child: CircleAvatar(
                    radius: 19,
                    backgroundColor: AppColors.primarySoft,
                    child: Text(
                      initial,
                      style: AppTypography.sectionTitle.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
              LexiHeroCard(
                title: 'Sẵn sàng học hôm nay?',
                description: 'Khám phá từ mới, ôn tập và luyện nói cùng AI.',
                action: LexiButton(
                  label: 'Xem kế hoạch học',
                  variant: LexiButtonVariant.light,
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => context.push(AppRoutes.learningPlan),
                ),
              ),
              StatGridRow(
                items: [
                  StatItem(value: '${vocab.totalCount}', label: 'Từ đã lưu'),
                  StatItem(value: '${vocab.dueCount}', label: 'Từ cần ôn'),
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
              LexiSectionTitle(
                title: 'Bắt đầu học',
                actionLabel: 'Kế hoạch học',
                onAction: () => context.push(AppRoutes.learningPlan),
              ),
              _ActionCard(
                icon: Icons.photo_camera_rounded,
                title: 'Quét văn bản thực tế',
                subtitle: 'Học từ hình ảnh hoặc sách',
                onTap: () => context.push(AppRoutes.ocrScan),
              ),
              _ActionCard(
                icon: Icons.psychology_rounded,
                title: 'Ôn tập từ vựng',
                subtitle: 'Ôn các từ đã lưu theo thẻ ghi nhớ',
                onTap: () => context.push(AppRoutes.review),
              ),
              _ActionCard(
                icon: Icons.forum_rounded,
                title: 'Luyện hội thoại với AI',
                subtitle: 'Thực hành giao tiếp theo tình huống',
                onTap: () => context.push(
                  AppRoutes.aiRoleplay,
                  extra: GoRouterState.of(context).uri.toString(),
                ),
              ),
              LexiSectionTitle(
                title: 'Từ mới thêm gần đây',
                actionLabel: 'Xem tất cả',
                onAction: () => context.go(AppRoutes.vocabulary),
              ),
              if (recentWord != null)
                WordListCard(
                  word: recentWord.word,
                  phonetic: recentWord.phonetic.isNotEmpty
                      ? recentWord.phonetic
                      : '—',
                  meaning: recentWord.meaning,
                  statusLabel: recentWord.status,
                  tone: recentWord.statusTone,
                  onTap: () => context.push(
                    '${AppRoutes.flashcardDetail}?id=${recentWord.id}',
                  ),
                )
              else
                LexiCard(
                  onTap: () => context.push(AppRoutes.ocrScan),
                  child: Row(
                    children: [
                      const LexiIconBox(icon: Icons.auto_stories_rounded),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chưa có từ vựng nào',
                              style: AppTypography.sectionTitle,
                            ),
                            Text(
                              'Quét văn bản hoặc thêm từ mới để bắt đầu',
                              style: AppTypography.kicker,
                            ),
                          ],
                        ),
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LexiCard(
      onTap: onTap,
      child: Row(
        children: [
          LexiIconBox(icon: icon),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.sectionTitle),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.kicker),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }
}
