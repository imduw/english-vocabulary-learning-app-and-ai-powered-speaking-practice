import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/review_controller.dart';

/// 12 · Review Result Screen
class ReviewResultScreen extends ConsumerWidget {
  const ReviewResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(reviewControllerProvider);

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
                onBack: () => context.go(AppRoutes.home),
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
                  StatItem(
                    value: session.elapsedLabel,
                    label: 'Thời gian học',
                  ),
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
                        Text('Tiến độ học tập', style: AppTypography.sectionTitle),
                        LexiTag(
                          label: '+${session.ratedCount} words',
                          tone: LexiTagTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LexiProgressBar(value: session.accuracyPercent / 100),
                    const SizedBox(height: 10),
                    Text(
                      'Bạn đang tiến bộ đều đặn. Hãy quay lại vào ngày mai để duy trì chuỗi ngày học.',
                      style: AppTypography.note,
                    ),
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
}

