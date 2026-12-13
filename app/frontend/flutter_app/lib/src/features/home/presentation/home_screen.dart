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

/// 04 · Home Screen - Premium Visual Redesign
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

    final streakText =
        progress.isLoading &&
            progress.summary == null &&
            progress.localStreak == 0
        ? '—'
        : '${progress.currentStreak} 🔥';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Header with Greeting & Profile Avatar
              LexiAppBar(
                titleWidget: ShaderMask(
                  shaderCallback: (bounds) =>
                      AppColors.logoGradient.createShader(bounds),
                  child: Text(
                    'LEXI',
                    style: AppTypography.screenTitle.copyWith(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                trailing: GestureDetector(
                  onTap: () => context.go(AppRoutes.profile),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryBorder,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.20),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 17,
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
              ),

              // 2. Featured Hero Card
              _HomeHeroCard(
                onTapCta: () => context.push(AppRoutes.learningPlan),
              ),
              const SizedBox(height: 12),

              // 3. Asymmetrical Gamified Stats Showcase
              _GamifiedStatsShowcase(
                totalWords: '${vocab.totalCount}',
                dueWords: '${vocab.dueCount}',
                streakValue: streakText,
              ),

              // 4. Activity Hub Section Header
              LexiSectionTitle(
                title: 'Bắt đầu học',
                actionLabel: 'Kế hoạch học',
                onAction: () => context.push(AppRoutes.learningPlan),
              ),

              // 5. Distinct Action Cards Matrix
              _DistinctActionCard(
                icon: Icons.photo_camera_rounded,
                title: 'Quét văn bản thực tế',
                subtitle: 'Học từ hình ảnh hoặc sách',
                badgeText: 'SCAN & OCR',
                badgeTone: LexiTagTone.info,
                iconColor: AppColors.primary,
                iconBgColor: AppColors.primarySoft,
                borderColor: AppColors.primaryBorder.withValues(alpha: 0.6),
                onTap: () => context.push(AppRoutes.ocrScan),
              ),
              _DistinctActionCard(
                icon: Icons.psychology_rounded,
                title: 'Ôn tập từ vựng',
                subtitle: 'Ôn các từ đã lưu theo thẻ ghi nhớ',
                badgeText: 'SPACED REPETITION',
                badgeTone: LexiTagTone.success,
                iconColor: AppColors.green,
                iconBgColor: AppColors.mint,
                borderColor: AppColors.line,
                onTap: () => context.push(AppRoutes.review),
              ),
              _DistinctActionCard(
                icon: Icons.forum_rounded,
                title: 'Luyện hội thoại với AI',
                subtitle: 'Thực hành giao tiếp theo tình huống',
                badgeText: 'AI PRACTICE',
                badgeTone: LexiTagTone.warning,
                iconColor: AppColors.orangeText,
                iconBgColor: AppColors.orangeSoft,
                borderColor: AppColors.line,
                onTap: () => context.push(
                  AppRoutes.aiRoleplay,
                  extra: GoRouterState.of(context).uri.toString(),
                ),
              ),

              // 6. Recent Word Spotlight Header
              LexiSectionTitle(
                title: 'Từ đã thêm',
                actionLabel: 'Xem tất cả',
                onAction: () => context.go(AppRoutes.vocabulary),
              ),

              // 7. Recent Word Card or Empty State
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chưa có từ vựng nào',
                              style: AppTypography.sectionTitle,
                            ),
                            const SizedBox(height: 2),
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

/// Rich Hero Card with decorative rings and high contrast CTA.
class _HomeHeroCard extends StatelessWidget {
  const _HomeHeroCard({required this.onTapCta});

  final VoidCallback onTapCta;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.hero),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Background decorative rings
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -50,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    'LỘ TRÌNH HÔM NAY',
                    style: AppTypography.tag.copyWith(
                      color: Colors.white,
                      fontSize: 8.5,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sẵn sàng học hôm nay?',
                  style: AppTypography.heroTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 4),
                Text(
                  'Khám phá từ mới, ôn tập flashcards và thực hành giao tiếp cùng AI.',
                  style: AppTypography.meaning.copyWith(
                    color: const Color(0xFFE8EBFF),
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 12),
                LexiButton(
                  label: 'Xem kế hoạch học',
                  variant: LexiButtonVariant.light,
                  small: true,
                  icon: Icons.arrow_forward_rounded,
                  onPressed: onTapCta,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asymmetrical Gamified Stats Layout: Featured Streak Card on Left, Dual Stats Stacked on Right.
class _GamifiedStatsShowcase extends StatelessWidget {
  const _GamifiedStatsShowcase({
    required this.totalWords,
    required this.dueWords,
    required this.streakValue,
  });

  final String totalWords;
  final String dueWords;
  final String streakValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left Featured Streak Card
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: AppColors.orange.withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.orangeSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🔥', style: TextStyle(fontSize: 15)),
                ),
                const SizedBox(height: 8),
                Text(
                  streakValue,
                  style: AppTypography.scoreDisplay.copyWith(
                    fontSize: 22,
                    color: AppColors.orangeText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'CHUỖI HỌC LIÊN TIẾP',
                  style: AppTypography.tag.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Right Dual Stats Column
        Expanded(
          flex: 6,
          child: Column(
            children: [
              _MiniStatTile(
                icon: Icons.menu_book_rounded,
                value: totalWords,
                label: 'Từ vựng đã lưu',
                iconColor: AppColors.primary,
                bgColor: AppColors.primarySoft,
              ),
              const SizedBox(height: 6),
              _MiniStatTile(
                icon: Icons.psychology_rounded,
                value: dueWords,
                label: 'Từ vựng cần ôn',
                iconColor: AppColors.green,
                bgColor: AppColors.mint,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  const _MiniStatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.iconColor,
    required this.bgColor,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color iconColor;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.stat),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 14, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppTypography.statValue.copyWith(fontSize: 14),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tag.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Distinctive Full-Width Action Card.
class _DistinctActionCard extends StatelessWidget {
  const _DistinctActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeTone,
    required this.iconColor,
    required this.iconBgColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final LexiTagTone badgeTone;
  final Color iconColor;
  final Color iconBgColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: AppTypography.sectionTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          LexiTag(label: badgeText, tone: badgeTone),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.kicker,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 18, color: iconColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
