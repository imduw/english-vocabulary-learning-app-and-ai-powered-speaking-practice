import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/review_controller.dart';

/// 11 · Review Session Screen (Spaced Repetition Flashcards)
class ReviewSessionScreen extends ConsumerStatefulWidget {
  const ReviewSessionScreen({super.key});

  @override
  ConsumerState<ReviewSessionScreen> createState() =>
      _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends ConsumerState<ReviewSessionScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(reviewControllerProvider.notifier).startSession(),
    );
  }

  Future<void> _handleBack() async {
    final session = ref.read(reviewControllerProvider);
    if (session.ratedCount > 0 && !session.isCompleted) {
      final confirm = await LexiConfirmDialog.show(
        context,
        title: 'Thoát phiên ôn tập?',
        message:
            'Bạn đang ôn tập dở phiên (${session.ratedCount}/${session.total} thẻ). Bạn có chắc muốn quay lại không?',
        cancelLabel: 'Ở lại',
        confirmLabel: 'Thoát',
      );
      if (!confirm || !mounted) return;
    }
    if (mounted) context.pop();
  }

  Future<void> _rate(ReviewRating rating) async {
    final completed = await ref
        .read(reviewControllerProvider.notifier)
        .rateCurrent(rating);
    if (completed && mounted) {
      context.pushReplacement(AppRoutes.reviewResult);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(reviewControllerProvider);
    final card = session.currentCard;

    if (session.queue.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              children: [
                LexiAppBar(
                  title: 'Ôn tập hôm nay',
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                LexiEmptyState(
                  icon: Icons.psychology_rounded,
                  title: 'Chưa có thẻ để ôn tập',
                  description: 'Hãy thêm từ vựng hoặc quét văn bản mới để bắt đầu phiên ôn tập.',
                  ctaLabel: 'Quét văn bản ngay',
                  ctaIcon: Icons.photo_camera_rounded,
                  onCta: () => context.push(AppRoutes.ocrScan),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pct = (session.progress * 100).round();

    return PopScope(
      canPop: session.ratedCount == 0 || session.isCompleted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LexiAppBar(
                  title: 'Ôn tập hôm nay',
                  subtitle:
                      'Thẻ ${session.currentIndex + 1} / ${session.total}',
                  showBack: true,
                  onBack: _handleBack,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Tiến độ', style: AppTypography.note),
                    Text('$pct%', style: AppTypography.button),
                  ],
                ),
                const SizedBox(height: 6),
                LexiProgressBar(value: session.progress),
                const SizedBox(height: 16),
                if (card != null)
                  GestureDetector(
                    onTap: () =>
                        ref.read(reviewControllerProvider.notifier).flipCard(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      constraints: const BoxConstraints(minHeight: 290),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 32,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.flashcardGradient(context),
                        borderRadius: BorderRadius.circular(
                          AppRadius.flashcard,
                        ),
                        border: Border.all(
                          color: AppColors.of(context).flashcardBorder,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const LexiTag(
                            label: 'CHẠM ĐỂ LẬT THẺ',
                            tone: LexiTagTone.info,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            session.isFlipped ? card.meaning : card.word,
                            style: AppTypography.wordDisplay,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            session.isFlipped
                                ? (card.example.isNotEmpty
                                      ? '“${card.example}”'
                                      : card.word)
                                : (card.phonetic.isNotEmpty
                                      ? card.phonetic
                                      : '—'),
                            style: AppTypography.phonetic.copyWith(
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            session.isFlipped
                                ? 'Chạm để quay lại mặt trước'
                                : 'Chạm để xem nghĩa',
                            style: AppTypography.note,
                          ),
                        ],
                      ),
                    ),
                  ),
                const LexiSectionTitle(
                  title: 'Bạn nhớ từ này tốt đến mức nào?',
                ),
                if (session.errorMessage != null) ...[
                  Text(
                    session.errorMessage!,
                    style: AppTypography.note.copyWith(
                      color: AppColors.of(context).red,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                ],
                if (session.isSavingReview) ...[
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ],
                Row(
                  children: [
                    _SrsButton(
                      label: 'Chưa nhớ',
                      color: AppColors.of(context).red,
                      onTap: session.isSavingReview
                          ? null
                          : () => _rate(ReviewRating.forgot),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Khó',
                      color: AppColors.of(context).orangeButton,
                      onTap: session.isSavingReview
                          ? null
                          : () => _rate(ReviewRating.hard),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Tốt',
                      color: AppColors.of(context).green,
                      onTap: session.isSavingReview
                          ? null
                          : () => _rate(ReviewRating.good),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Dễ',
                      color: AppColors.of(context).primary,
                      onTap: session.isSavingReview
                          ? null
                          : () => _rate(ReviewRating.easy),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Lịch ôn được điều chỉnh theo mức độ ghi nhớ.',
                  style: AppTypography.note,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SrsButton extends StatelessWidget {
  const _SrsButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.button.copyWith(
              color: Colors.white,
              fontSize: 11,
            ),
          ),
        ),
      ),
    );
  }
}
