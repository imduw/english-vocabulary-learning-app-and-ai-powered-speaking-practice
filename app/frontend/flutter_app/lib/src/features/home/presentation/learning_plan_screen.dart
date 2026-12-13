import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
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

/// Full-screen Learning Plan (4 recommended steps, no charts or daily minute goals)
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
        desc: 'Sử dụng OCR để nhận diện từ vựng từ hình ảnh hoặc văn bản.',
        cta: 'Quét ngay',
        onCta: () => context.push(AppRoutes.ocrScan),
        cta2: null,
        onCta2: null,
      ),
      (
        id: 2,
        icon: Icons.psychology_rounded,
        title: '2. Ôn tập từ vựng',
        desc: 'Ôn các Flashcard đã lưu và những từ đến hạn.',
        cta: 'Ôn tập',
        onCta: () => context.push(AppRoutes.review),
        cta2: null,
        onCta2: null,
      ),
      (
        id: 3,
        icon: Icons.mic_rounded,
        title: '3. Luyện nói',
        desc: 'Luyện phát âm và thực hành hội thoại với AI.',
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
        desc: 'Xem lại những từ vừa học và củng cố kiến thức.',
        cta: 'Mở kho từ',
        onCta: () => context.go(AppRoutes.vocabulary),
        cta2: null,
        onCta2: null,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Kế hoạch học tập',
                subtitle: 'Lộ trình gợi ý cho phiên học hiện tại',
                showBack: true,
                onBack: () => context.pop(),
              ),
              ...steps.map((step) {
                final isDone = completedSteps.contains(step.id);
                return LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LexiIconBox(icon: step.icon),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: AppTypography.sectionTitle,
                                ),
                                const SizedBox(height: 4),
                                Text(step.desc, style: AppTypography.kicker),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          LexiFilterChip(
                            label: isDone ? 'Xong' : 'Đánh dấu',
                            icon: Icons.check_rounded,
                            selected: isDone,
                            onTap: () => controller.toggleStep(step.id),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          LexiButton(
                            label: step.cta,
                            variant: LexiButtonVariant.soft,
                            small: true,
                            icon: Icons.arrow_forward_rounded,
                            onPressed: step.onCta,
                          ),
                          if (step.cta2 != null && step.onCta2 != null) ...[
                            const SizedBox(width: 8),
                            LexiButton(
                              label: step.cta2!,
                              variant: LexiButtonVariant.outline,
                              small: true,
                              onPressed: step.onCta2,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              }),
              Text(
                'Bạn có thể thực hiện các bước theo thứ tự gợi ý hoặc chọn trực tiếp hoạt động muốn luyện tập.',
                style: AppTypography.note,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
