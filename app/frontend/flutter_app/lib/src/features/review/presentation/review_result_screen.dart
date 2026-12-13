import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../application/review_controller.dart';
import '../application/progress_controller.dart';

/// 12 · Review Result Screen
class ReviewResultScreen extends ConsumerWidget {
  const ReviewResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(reviewControllerProvider);
    final progress = ref.watch(progressControllerProvider);
    final authenticated = ref.watch(authControllerProvider).isAuthenticated;
    final summary = progress.summary;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Kết quả ôn tập',
                showBack: true,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.home);
                  }
                },
              ),
              const SizedBox(height: 8),
              const Text(
                '🎉',
                style: TextStyle(fontSize: 60),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Làm tốt lắm!',
                style: AppTypography.screenTitle.copyWith(fontSize: 26),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Bạn đã hoàn thành buổi ôn tập hôm nay.',
                style: AppTypography.kicker,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              StatGridRow(
                items: [
                  StatItem(
                    value: '${session.ratedCount}',
                    label: 'Số thẻ đã ôn',
                  ),
                  StatItem(
                    value: '${session.accuracyPercent}%',
                    label: 'Độ chính xác',
                  ),
                  StatItem(value: session.elapsedLabel, label: 'Thời gian học'),
                ],
              ),
              const SizedBox(height: 16),
              LexiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Tiến độ học tập',
                          style: AppTypography.sectionTitle,
                        ),
                        LexiTag(
                          label: '+${session.ratedCount} lượt ôn',
                          tone: LexiTagTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (summary != null) ...[
                      Text(
                        'Tổng lượt ôn: ${summary['total_reviews']} · Đến hạn hôm nay: ${summary['due_today_count']}',
                        style: AppTypography.note,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Chuỗi ngày học: ${progress.currentStreak} · Đã thuộc: ${summary['mastered_count']} thẻ',
                        style: AppTypography.note,
                      ),
                    ] else if (!authenticated) ...[
                      Text(
                        'Guest: tiến độ và lượt ôn được lưu riêng trên thiết bị này.',
                        style: AppTypography.note,
                      ),
                    ] else if (progress.isLoading || progress.isSyncing) ...[
                      const Center(child: CircularProgressIndicator()),
                    ] else ...[
                      Text(
                        'Chưa tải được thống kê từ máy chủ.',
                        style: AppTypography.note,
                      ),
                    ],
                    if (progress.errorMessage != null && authenticated) ...[
                      const SizedBox(height: 4),
                      Text(
                        progress.errorMessage!,
                        style: AppTypography.note.copyWith(
                          color: AppColors.of(context).red,
                        ),
                      ),
                    ],
                    if (progress.history.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Lịch sử gần đây',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 8),
                      for (final (index, event)
                          in progress.history.take(5).indexed) ...[
                        if (index > 0) const Divider(height: 12, thickness: 1),
                        Row(
                          children: [
                            Icon(
                              _qualityIcon(event['quality']),
                              size: 16,
                              color: _qualityColor(event['quality'], context),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _qualityLabel(event['quality']),
                                style: AppTypography.kicker.copyWith(
                                  color: AppColors.of(context).ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              _formatDate(event['reviewed_at']),
                              style: AppTypography.note,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Về trang chủ',
                fullWidth: true,
                onPressed: () => context.go(AppRoutes.home),
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Luyện nói',
                icon: Icons.mic_rounded,
                variant: LexiButtonVariant.outline,
                fullWidth: true,
                onPressed: () => context.push(AppRoutes.speaking),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _qualityIcon(dynamic quality) => switch (quality) {
    0 => Icons.close_rounded,
    1 || 2 => Icons.trending_down_rounded,
    3 => Icons.remove_rounded,
    4 => Icons.thumb_up_alt_outlined,
    5 => Icons.bolt_rounded,
    _ => Icons.check_rounded,
  };

  Color _qualityColor(dynamic quality, BuildContext context) =>
      switch (quality) {
        0 => AppColors.of(context).red,
        1 || 2 => AppColors.of(context).orangeText,
        3 => AppColors.of(context).textMuted,
        4 || 5 => AppColors.of(context).primary,
        _ => AppColors.of(context).textSecondary,
      };

  String _qualityLabel(dynamic quality) => switch (quality) {
    0 => 'Chưa nhớ',
    1 || 2 => 'Khó',
    3 => 'Tạm ổn',
    4 => 'Tốt',
    5 => 'Dễ',
    _ => 'Đã ôn',
  };

  String _formatDate(dynamic value) {
    if (value is! String) return 'Thời điểm không rõ';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return 'Thời điểm không rõ';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }
}
