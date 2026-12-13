import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/roleplay_controller.dart';

class AiRoleplayPreviewScreen extends ConsumerWidget {
  const AiRoleplayPreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(roleplayControllerProvider);
    final scenario = state.scenarioDraft;
    if (scenario == null) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              children: [
                LexiAppBar(
                  title: 'Xem trước tình huống',
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                const Expanded(
                  child: Center(child: Text('Chưa có kịch bản để xem trước.')),
                ),
                LexiButton(
                  label: 'Quay lại nhập tình huống',
                  fullWidth: true,
                  onPressed: () => context.go(AppRoutes.aiRoleplay),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            children: [
              LexiAppBar(
                title: 'Xem trước tình huống',
                subtitle: 'Kiểm tra kịch bản trước khi bắt đầu',
                showBack: true,
                onBack: () => context.pop(),
              ),
              if (state.errorMessage != null)
                _ErrorNotice(message: state.errorMessage!),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    LexiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scenario.title,
                            style: AppTypography.sectionTitle,
                          ),
                          const SizedBox(height: 12),
                          _PreviewField(
                            label: 'Bối cảnh',
                            value: scenario.context,
                          ),
                          _PreviewField(
                            label: 'Vai trò của AI',
                            value: scenario.aiRole,
                          ),
                          _PreviewField(
                            label: 'Vai trò của bạn',
                            value: scenario.learnerRole,
                          ),
                          _PreviewField(
                            label: 'Mục tiêu giao tiếp',
                            value: scenario.goal,
                          ),
                          _PreviewField(
                            label: 'Trình độ tiếng Anh',
                            value: _levelLabel(state.scenarioLevel),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Nội dung có thể gặp',
                            style: AppTypography.button,
                          ),
                          const SizedBox(height: 6),
                          for (final point in scenario.talkingPoints)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 6,
                                    color: AppColors.of(context).primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      point,
                                      style: AppTypography.note,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            'Cách mở đầu: ${scenario.openingApproach}',
                            style: AppTypography.note,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'AI sẽ nhập vai và trò chuyện tự nhiên bằng tiếng Anh; bạn tự quyết định câu trả lời, không có hội thoại soạn sẵn để học thuộc.',
                      style: AppTypography.note,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              LexiButton(
                label: 'Bắt đầu luyện tập',
                icon: Icons.chat_bubble_outline_rounded,
                fullWidth: true,
                isLoading: state.isLoading || state.isGeneratingScenario,
                onPressed: state.isLoading || state.isGeneratingScenario
                    ? null
                    : () async {
                        final controller = ref.read(
                          roleplayControllerProvider.notifier,
                        );
                        await controller.start();
                        if (context.mounted &&
                            ref.read(roleplayControllerProvider).session !=
                                null) {
                          context.pop();
                        }
                      },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: LexiButton(
                      label: 'Chỉnh sửa',
                      variant: LexiButtonVariant.outline,
                      fullWidth: true,
                      onPressed: state.isLoading || state.isGeneratingScenario
                          ? null
                          : () => context.pop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LexiButton(
                      label: 'Tạo lại kịch bản',
                      variant: LexiButtonVariant.soft,
                      fullWidth: true,
                      isLoading: state.isGeneratingScenario,
                      onPressed: state.scenarioDescription == null
                          ? null
                          : () => ref
                                .read(roleplayControllerProvider.notifier)
                                .generateScenario(
                                  description: state.scenarioDescription!,
                                  level: state.scenarioLevel,
                                ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewField extends StatelessWidget {
  const _PreviewField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.button),
        const SizedBox(height: 3),
        Text(value, style: AppTypography.note),
      ],
    ),
  );
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      message,
      style: AppTypography.note.copyWith(color: AppColors.of(context).red),
    ),
  );
}

String _levelLabel(String? level) => switch (level) {
  'A1' => 'A1 · Mới bắt đầu',
  'A2' => 'A2 · Cơ bản',
  'B1' => 'B1 · Trung cấp',
  'B2' => 'B2 · Trên trung cấp',
  'C1' => 'C1 · Nâng cao',
  'C2' => 'C2 · Thành thạo',
  _ => 'Thông dụng',
};
