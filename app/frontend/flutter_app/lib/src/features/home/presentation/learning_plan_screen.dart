import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';

class LearningPlanController extends Notifier<Set<int>> {
  @override
  Set<int> build() => <int>{};

  void toggleStep(int stepId) {
    final next = Set<int>.from(state);
    if (next.contains(stepId)) {
      next.remove(stepId);
    } else {
      next.add(stepId);
    }
    state = next;
  }
}

final learningPlanControllerProvider =
    NotifierProvider<LearningPlanController, Set<int>>(
      LearningPlanController.new,
    );

/// Full-screen Learning Plan - Premium Connected Journey Redesign
class LearningPlanScreen extends ConsumerWidget {
  const LearningPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedSteps = ref.watch(learningPlanControllerProvider);
    final controller = ref.read(learningPlanControllerProvider.notifier);

    final steps = [
      (
        id: 1,
        icon: Icons.photo_camera_rounded,
        title: '1. Quét từ mới',
        desc: 'Sử dụng OCR để nhận diện từ vựng từ hình ảnh hoặc sách.',
        cta: 'Quét ngay',
        onCta: () => context.push(AppRoutes.ocrScan),
        cta2: null,
        onCta2: null,
      ),
      (
        id: 2,
        icon: Icons.psychology_rounded,
        title: '2. Ôn tập từ vựng',
        desc: 'Ôn các từ vựng đã lưu và những từ đến hạn hôm nay.',
        cta: 'Ôn tập ngay',
        onCta: () => context.push(AppRoutes.review),
        cta2: null,
        onCta2: null,
      ),
      (
        id: 3,
        icon: Icons.mic_rounded,
        title: '3. Luyện nói',
        desc: 'Luyện phát âm câu mẫu và thực hành giao tiếp theo tình huống.',
        cta: 'Luyện nói',
        onCta: () => context.push(AppRoutes.speaking),
        cta2: 'Hội thoại AI',
        onCta2: () => context.push(
          AppRoutes.aiRoleplay,
          extra: GoRouterState.of(context).uri.toString(),
        ),
      ),
      (
        id: 4,
        icon: Icons.menu_book_rounded,
        title: '4. Kiểm tra lại',
        desc: 'Xem lại toàn bộ danh sách từ vừa học và làm chủ kho từ.',
        cta: 'Mở kho từ',
        onCta: () => context.go(AppRoutes.vocabulary),
        cta2: null,
        onCta2: null,
      ),
    ];

    final progressRatio = completedSteps.length / steps.length;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              LexiAppBar(
                title: 'Kế hoạch học tập',
                subtitle: 'Lộ trình gợi ý cho phiên học hiện tại',
                showBack: true,
                onBack: () => context.pop(),
              ),

              // Summary Progress Banner Card
              _PlanSummaryCard(
                completedCount: completedSteps.length,
                totalCount: steps.length,
                progressRatio: progressRatio,
              ),
              const SizedBox(height: 20),

              // Connected Timeline Journey List
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: steps.length,
                itemBuilder: (context, index) {
                  final step = steps[index];
                  final isDone = completedSteps.contains(step.id);
                  final isLast = index == steps.length - 1;

                  return _TimelineStepTile(
                    stepNumber: step.id,
                    stepIcon: step.icon,
                    title: step.title,
                    desc: step.desc,
                    cta: step.cta,
                    onCta: step.onCta,
                    cta2: step.cta2,
                    onCta2: step.onCta2,
                    isDone: isDone,
                    isLast: isLast,
                    onToggleDone: () => controller.toggleStep(step.id),
                  );
                },
              ),

              const SizedBox(height: 12),
              Text(
                'Bạn có thể thực hiện các bước theo thứ tự gợi ý hoặc chọn trực tiếp hoạt động muốn luyện tập.',
                style: AppTypography.note,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Summary Progress Header Card.
class _PlanSummaryCard extends StatelessWidget {
  const _PlanSummaryCard({
    required this.completedCount,
    required this.totalCount,
    required this.progressRatio,
  });

  final int completedCount;
  final int totalCount;
  final double progressRatio;

  @override
  Widget build(BuildContext context) {
    final pct = (progressRatio * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: AppColors.of(context).primaryBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.of(context).primary.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.of(context).primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.insights_rounded,
                      size: 20,
                      color: AppColors.of(context).primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tiến độ lộ trình',
                        style: AppTypography.sectionTitle,
                      ),
                      Text(
                        '$completedCount / $totalCount bước đã hoàn thành',
                        style: AppTypography.kicker,
                      ),
                    ],
                  ),
                ],
              ),
              LexiTag(
                label: '$pct%',
                tone: completedCount == totalCount
                    ? LexiTagTone.success
                    : LexiTagTone.info,
              ),
            ],
          ),
          const SizedBox(height: 14),
          LexiProgressBar(value: progressRatio),
        ],
      ),
    );
  }
}

/// Connected Timeline Step Tile with vertical line connector and node ring.
class _TimelineStepTile extends StatelessWidget {
  const _TimelineStepTile({
    required this.stepNumber,
    required this.stepIcon,
    required this.title,
    required this.desc,
    required this.cta,
    required this.onCta,
    this.cta2,
    this.onCta2,
    required this.isDone,
    required this.isLast,
    required this.onToggleDone,
  });

  final int stepNumber;
  final IconData stepIcon;
  final String title;
  final String desc;
  final String cta;
  final VoidCallback onCta;
  final String? cta2;
  final VoidCallback? onCta2;
  final bool isDone;
  final bool isLast;
  final VoidCallback onToggleDone;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline Node & Connector Line Column
          SizedBox(
            width: 36,
            child: Column(
              children: [
                // Node Ring
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone
                        ? AppColors.of(context).green
                        : AppColors.of(context).surfaceElevated,
                    border: Border.all(
                      color: isDone
                          ? AppColors.of(context).green
                          : AppColors.of(context).primaryBorder,
                      width: isDone ? 0 : 2,
                    ),
                    boxShadow: isDone
                        ? [
                            BoxShadow(
                              color: AppColors.of(context).green
                                  .withValues(alpha: 0.35),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: isDone
                      ? const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Colors.white,
                        )
                      : Text(
                          '$stepNumber',
                          style: AppTypography.button.copyWith(
                            color: AppColors.of(context).primary,
                            fontSize: 13,
                          ),
                        ),
                ),
                // Connector Line
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: isDone
                          ? AppColors.of(context).green.withValues(alpha: 0.5)
                          : AppColors.of(context).line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Step Content Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDone
                    ? AppColors.of(context).surface.withValues(alpha: 0.70)
                    : AppColors.of(context).surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: isDone
                      ? AppColors.of(context).line
                      : AppColors.of(context).primaryBorder
                            .withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LexiIconBox(icon: stepIcon),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTypography.sectionTitle.copyWith(
                                decoration: isDone
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: isDone
                                    ? AppColors.of(context).textMuted
                                    : AppColors.of(context).ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(desc, style: AppTypography.kicker),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      LexiFilterChip(
                        label: isDone ? 'Xong' : 'Đánh dấu',
                        icon: Icons.check_rounded,
                        selected: isDone,
                        onTap: onToggleDone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      LexiButton(
                        label: cta,
                        variant: isDone
                            ? LexiButtonVariant.outline
                            : LexiButtonVariant.soft,
                        small: true,
                        icon: Icons.arrow_forward_rounded,
                        onPressed: onCta,
                      ),
                      if (cta2 != null && onCta2 != null) ...[
                        const SizedBox(width: 8),
                        LexiButton(
                          label: cta2!,
                          variant: LexiButtonVariant.outline,
                          small: true,
                          onPressed: onCta2,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
