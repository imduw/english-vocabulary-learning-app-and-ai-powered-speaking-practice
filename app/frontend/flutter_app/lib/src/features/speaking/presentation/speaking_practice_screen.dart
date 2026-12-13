import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../speech/application/speech_messages.dart';
import '../../speech/domain/speech_models.dart';
import '../application/speaking_controller.dart';

/// 13 · Speaking Practice Screen - Emerald Green Dark Mode
class SpeakingPracticeScreen extends ConsumerStatefulWidget {
  const SpeakingPracticeScreen({super.key});

  @override
  ConsumerState<SpeakingPracticeScreen> createState() =>
      _SpeakingPracticeScreenState();
}

class _SpeakingPracticeScreenState
    extends ConsumerState<SpeakingPracticeScreen> {
  late final SpeakingController _controller;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(speakingControllerProvider.notifier);
    _lifecycle = AppLifecycleListener(onHide: _controller.releaseMicrophone);
    Future.microtask(_controller.loadPracticePrompt);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    Future.microtask(_controller.releaseMicrophone);
    super.dispose();
  }

  String _status(SpeechSnapshot speech) => switch (speech.phase) {
    SpeechPhase.requestingPermission => 'Đang xin quyền micro…',
    SpeechPhase.connecting => 'Đang chuẩn bị, chưa nói vội…',
    SpeechPhase.listening => 'Đang nghe. Ứng dụng tự dừng khi bạn ngừng nói.',
    SpeechPhase.paused => 'Đã tạm dừng.',
    SpeechPhase.finalizing => 'Đang hoàn tất nhận diện…',
    SpeechPhase.completed =>
      speech.endReason == SpeechEndReason.maxDuration
          ? 'Đã dừng vì đạt thời lượng tối đa.'
          : 'Đã nhận diện xong.',
    SpeechPhase.idle || SpeechPhase.failed => 'Cho phép microphone khi được yêu cầu. Âm thanh được gửi tới hệ thống nhận diện.',
  };

  @override
  Widget build(BuildContext context) {
    final speaking = ref.watch(speakingControllerProvider);
    final controller = _controller;
    final speech = speaking.speech;
    final isPreparing =
        speech.phase == SpeechPhase.requestingPermission ||
        speech.phase == SpeechPhase.connecting ||
        speech.phase == SpeechPhase.finalizing;

    return PopScope(
      canPop: !speech.isBusy && !speaking.isSpeaking,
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
                  subtitle: 'Luyện nói với câu ví dụ trong kho từ vựng',
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                LexiCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Giọng phát âm', style: AppTypography.sectionTitle),
                      const LexiTag(label: 'Anh - Anh', tone: LexiTagTone.info),
                    ],
                  ),
                ),
                LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (speaking.practiceWord.isNotEmpty) ...[
                        LexiTag(
                          label: 'TỪ: ${speaking.practiceWord.toUpperCase()}',
                          tone: LexiTagTone.info,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (speaking.isLoadingPrompt)
                        const Center(child: CircularProgressIndicator())
                      else if (speaking.promptSentence.isNotEmpty)
                        Text(
                          '“${speaking.promptSentence}”',
                          style: AppTypography.heroTitle.copyWith(
                            color: AppColors.of(context).ink,
                            fontSize: 18,
                          ),
                        ),
                      if (speaking.promptSentence.isNotEmpty) ...[
                        const SizedBox(height: 14),
                      ],
                      LexiButton(
                        icon: Icons.volume_up_rounded,
                        variant: LexiButtonVariant.soft,
                        small: true,
                        isLoading: speaking.isSpeaking,
                        label: speaking.isSpeaking
                            ? 'Đang phát câu mẫu'
                            : 'Nghe câu mẫu',
                        onPressed:
                            speech.isBusy ||
                                speaking.isSpeaking ||
                                speaking.isLoadingPrompt ||
                                speaking.promptSentence.isEmpty
                            ? null
                            : controller.playSample,
                      ),
                    ],
                  ),
                ),
                if (speaking.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _MessageCard(
                    message: speaking.errorMessage!,
                    color: AppColors.of(context).red,
                    icon: Icons.error_outline,
                  ),
                  if (speaking.promptSentence.isEmpty &&
                      !speaking.isLoadingPrompt)
                    TextButton(
                      onPressed: controller.loadPracticePrompt,
                      child: const Text('Thử tải lại câu luyện'),
                    ),
                ],
                const LexiSectionTitle(title: 'Đến lượt bạn'),
                Container(
                  height: 90,
                  decoration: BoxDecoration(
                    color: speaking.hasTranscript
                        ? AppColors.of(context).waveSuccess
                        : AppColors.of(context).primarySoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: speaking.hasTranscript
                          ? AppColors.of(context).green.withValues(alpha: 0.3)
                          : AppColors.of(context).primaryBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(12, (index) {
                      final shape = index % 3 == 0
                          ? 60.0
                          : (index % 2 == 0 ? 42.0 : 20.0);
                      final height = speech.isRecording
                          ? 6 + shape * speech.level
                          : shape;
                      return Container(
                        width: 4,
                        height: height,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 14),
                LexiButton(
                  label: isPreparing
                      ? 'Đang xử lý'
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
                  isLoading: isPreparing,
                  onPressed:
                      speaking.isSpeaking ||
                          isPreparing ||
                          speaking.isLoadingPrompt ||
                          speaking.promptSentence.isEmpty
                      ? null
                      : controller.toggleRecording,
                ),
                if (speech.isRecording ||
                    speech.phase == SpeechPhase.paused) ...[
                  const SizedBox(height: 8),
                  LexiButton(
                    label: speech.phase == SpeechPhase.paused
                        ? 'Tiếp tục'
                        : 'Tạm dừng',
                    icon: speech.phase == SpeechPhase.paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    variant: LexiButtonVariant.soft,
                    fullWidth: true,
                    onPressed: controller.togglePause,
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  _status(speech),
                  style: AppTypography.note,
                  textAlign: TextAlign.center,
                ),
                if (speech.failure != null) ...[
                  const SizedBox(height: 8),
                  _MessageCard(
                    message: speechFailureMessage(speech.failure!),
                    color: AppColors.of(context).red,
                    icon: Icons.error_outline,
                  ),
                ],
                if (speech.failure ==
                    SpeechFailureCode.permissionPermanentlyDenied)
                  TextButton(
                    onPressed: controller.openPermissionSettings,
                    child: const Text('Mở Cài đặt'),
                  ),
                for (final issue in speech.issues) ...[
                  const SizedBox(height: 8),
                  Text(
                    audioIssueMessage(issue),
                    style: AppTypography.note,
                    textAlign: TextAlign.center,
                  ),
                ],
                LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bản nhận dạng', style: AppTypography.sectionTitle),
                      const SizedBox(height: 6),
                      Text(
                        speaking.transcript.isNotEmpty ? speaking.transcript : 'Nội dung nhận diện giọng nói sẽ hiển thị tại đây…',
                        style: AppTypography.meaning,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Âm thanh được truyền an toàn tới hệ thống nhận diện; ứng dụng không lưu bản ghi. Cần đăng nhập và có kết nối Internet.',
                  style: AppTypography.note,
                  textAlign: TextAlign.center,
                ),
                if (speaking.hasTranscript) ...[
                  const SizedBox(height: 10),
                  LexiButton(
                    label: 'Xem đánh giá',
                    icon: Icons.arrow_forward_rounded,
                    fullWidth: true,
                    onPressed: () => context.push(AppRoutes.speakingFeedback),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return LexiCard(
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.meaning.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
