import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/speaking_controller.dart';

/// 14 · Speaking Feedback Screen
class SpeakingFeedbackScreen extends ConsumerWidget {
  const SpeakingFeedbackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speaking = ref.watch(speakingControllerProvider);
    final score = speaking.scorePercent;
    final missed = speaking.firstMissedWord;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Kết quả luyện nói',
                subtitle: 'Bạn đã rất cố gắng! Hãy tiếp tục luyện tập.',
                showBack: true,
                onBack: () => context.pop(),
              ),
              LexiCard(
                child: Column(
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$score',
                            style: AppTypography.scoreDisplay,
                          ),
                          TextSpan(
                            text: '/100',
                            style: AppTypography.sectionTitle.copyWith(
                              color: AppColors.of(context).primary,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Mức độ khớp nội dung', style: AppTypography.kicker),
                    const SizedBox(height: 10),
                    LexiProgressBar(value: score / 100),
                    const SizedBox(height: 8),
                    Text(
                      'Điểm ước tính theo số từ được nhận dạng đúng thứ tự; không phải phân tích ngữ âm chuyên sâu.',
                      style: AppTypography.note,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const LexiSectionTitle(title: 'Đối chiếu từng từ'),
              LexiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 6,
                      children: speaking.wordDiffs.map((token) {
                        return Text(
                          token.word,
                          style: AppTypography.body.copyWith(
                            color: token.matched
                                ? AppColors.of(context).green
                                : AppColors.of(context).red,
                            fontWeight: token.matched
                                ? FontWeight.w700
                                : FontWeight.w500,
                            decoration: token.matched
                                ? TextDecoration.none
                                : TextDecoration.underline,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Xanh: nhận diện đúng · Đỏ: cần kiểm tra lại từ này',
                      style: AppTypography.note,
                    ),
                    if (speaking.uncertainWords.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Máy nghe chưa chắc: ${speaking.uncertainWords.join(', ')}. '
                        'Có thể do tiếng ồn hoặc cách nói, không có nghĩa là bạn phát âm sai.',
                        style: AppTypography.note,
                      ),
                    ],
                  ],
                ),
              ),
              const LexiSectionTitle(title: 'Gợi ý cải thiện'),
              LexiCard(
                child: Row(
                  children: [
                    const LexiIconBox(icon: Icons.lightbulb_outline_rounded),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        missed.isNotEmpty
                            ? 'Nghe lại câu mẫu, chú ý từ “$missed”, sau đó thử thêm một lần.'
                            : 'Nội dung nhận diện khớp toàn bộ câu mẫu!',
                        style: AppTypography.meaning,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              LexiButton(
                label: 'Thử lại',
                fullWidth: true,
                onPressed: () {
                  ref.read(speakingControllerProvider.notifier).resetSession();
                  context.pop();
                },
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Hoàn thành',
                variant: LexiButtonVariant.outline,
                fullWidth: true,
                onPressed: () => context.go(AppRoutes.home),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
