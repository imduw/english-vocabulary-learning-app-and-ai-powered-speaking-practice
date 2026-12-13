import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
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
                    if (progress.pendingReviewCount > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        authenticated
                            ? '${progress.pendingReviewCount} lượt ôn đang chờ đồng bộ.'
                            : '${progress.pendingReviewCount} lượt ôn được lưu trên thiết bị Guest.',
                        style: AppTypography.note,
                      ),
                    ],
                    if (progress.notice != null) ...[
                      const SizedBox(height: 4),
                      Text(progress.notice!, style: AppTypography.note),
                    ],
                    if (progress.errorMessage != null && authenticated) ...[
                      const SizedBox(height: 4),
                      Text(progress.errorMessage!, style: AppTypography.note),
                    ],
                    if (progress.history.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Lịch sử gần đây',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 4),
                      for (final event in progress.history.take(5))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '${_qualityLabel(event['quality'])} · ${_formatDate(event['reviewed_at'])}',
                            style: AppTypography.note,
                          ),
                        ),
                    ],
                    if (authenticated) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: progress.isSyncing
                              ? null
                              : () => ref
                                    .read(progressControllerProvider.notifier)
                                    .syncNow(force: true),
                          icon: progress.isSyncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded),
                          label: const Text('Đồng bộ tiến độ'),
                        ),
                      ),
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
