import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/speaking_controller.dart';

/// 13 · Speaking Practice Screen
class SpeakingPracticeScreen extends ConsumerWidget {
  const SpeakingPracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speaking = ref.watch(speakingControllerProvider);
    final controller = ref.read(speakingControllerProvider.notifier);

    return PopScope(
      canPop:
          !speaking.isRecording &&
          !speaking.isInitializing &&
          !speaking.isSpeaking,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        controller.stopForNavigation().then((_) {
          if (context.mounted) context.pop();
        });
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LexiAppBar(
                  title: 'Luyện nói',
                  subtitle: 'Nghe mẫu, sau đó đọc thành tiếng',
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LexiTag(label: speaking.levelTag, tone: LexiTagTone.info),
                      const SizedBox(height: 14),
                      Text(
                        '“${speaking.promptSentence}”',
                        style: AppTypography.heroTitle.copyWith(
                          color: AppColors.ink,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 14),
                      LexiButton(
                        icon: Icons.volume_up_rounded,
                        variant: LexiButtonVariant.soft,
                        small: true,
                        isLoading: speaking.isSpeaking,
                        label: speaking.isSpeaking
                            ? 'Đang phát câu mẫu'
                            : 'Nghe câu mẫu',
                        onPressed: controller.playSample,
                      ),
                    ],
                  ),
                ),
                if (speaking.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  LexiCard(
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.red),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            speaking.errorMessage!,
                            style: AppTypography.meaning.copyWith(
                              color: AppColors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const LexiSectionTitle(title: 'Đến lượt bạn'),
                Container(
                  height: 90,
                  decoration: BoxDecoration(
                    color: speaking.hasTranscript
                        ? AppColors.waveSuccess
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(12, (i) {
                      final height = i % 3 == 0
                          ? 60.0
                          : (i % 2 == 0 ? 42.0 : 20.0);
                      return Container(
                        width: 4,
                        height: height,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF687CF0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 14),
                LexiButton(
                  label: speaking.isInitializing
                      ? 'Đang khởi tạo'
                      : speaking.isRecording
                      ? 'Dừng ghi âm'
                      : 'Bắt đầu nói',
                  icon: speaking.isRecording
                      ? Icons.stop_rounded
                      : Icons.mic_rounded,
                  variant: speaking.isRecording
                      ? LexiButtonVariant.danger
                      : LexiButtonVariant.primary,
                  fullWidth: true,
                  isLoading: speaking.isInitializing,
                  onPressed: speaking.isSpeaking
                      ? null
                      : controller.toggleRecording,
                ),
                const SizedBox(height: 10),
                Text(
                  'Nhận dạng dùng dịch vụ giọng nói của thiết bị hoặc trình duyệt và có thể cần Internet. Ứng dụng không lưu bản ghi âm.',
                  style: AppTypography.note,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bản nhận dạng', style: AppTypography.sectionTitle),
                      const SizedBox(height: 6),
                      Text(
                        speaking.hasTranscript ? speaking.transcript : 'Nội dung nhận diện giọng nói sẽ hiển thị tại đây…',
                        style: AppTypography.meaning,
                      ),
                    ],
                  ),
                ),
                if (speaking.hasTranscript)
                  LexiButton(
                    label: 'Xem đánh giá',
                    icon: Icons.arrow_forward_rounded,
                    fullWidth: true,
                    onPressed: () => context.push(AppRoutes.speakingFeedback),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
