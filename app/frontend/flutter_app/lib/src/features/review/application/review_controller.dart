import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../../data/local/app_database.dart';
import '../../vocabulary/application/vocabulary_controller.dart';
import '../../profile/application/profile_controller.dart';
import 'progress_controller.dart';

enum ReviewRating { forgot, hard, good, easy }

class ReviewSessionState {
  const ReviewSessionState({
    this.queue = const [],
    this.currentIndex = 0,
    this.isFlipped = false,
    this.ratedCount = 0,
    this.goodOrEasyCount = 0,
    this.startedAt,
    this.isCompleted = false,
    this.isSavingReview = false,
    this.errorMessage,
  });

  final List<VocabCardItem> queue;
  final int currentIndex;
  final bool isFlipped;
  final int ratedCount;
  final int goodOrEasyCount;
  final DateTime? startedAt;
  final bool isCompleted;
  final bool isSavingReview;
  final String? errorMessage;

  int get total => queue.length;
  VocabCardItem? get currentCard =>
      currentIndex < queue.length ? queue[currentIndex] : null;
  double get progress =>
      total == 0 ? 0 : (currentIndex / total).clamp(0.0, 1.0);
  int get accuracyPercent =>
      ratedCount == 0 ? 100 : ((goodOrEasyCount / ratedCount) * 100).round();

  String get elapsedLabel {
    if (startedAt == null) return '1m';
    final mins = DateTime.now().difference(startedAt!).inMinutes;
    return mins < 1 ? '1m' : '${mins}m';
  }

  ReviewSessionState copyWith({
    List<VocabCardItem>? queue,
    int? currentIndex,
    bool? isFlipped,
    int? ratedCount,
    int? goodOrEasyCount,
    DateTime? startedAt,
    bool? isCompleted,
    bool? isSavingReview,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ReviewSessionState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isFlipped: isFlipped ?? this.isFlipped,
      ratedCount: ratedCount ?? this.ratedCount,
      goodOrEasyCount: goodOrEasyCount ?? this.goodOrEasyCount,
      startedAt: startedAt ?? this.startedAt,
      isCompleted: isCompleted ?? this.isCompleted,
      isSavingReview: isSavingReview ?? this.isSavingReview,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ReviewController extends Notifier<ReviewSessionState> {
  @override
  ReviewSessionState build() => const ReviewSessionState();

  void startSession() {
    final all = ref.read(vocabularyControllerProvider).items;
    final prioritized = [
      ...all.where((w) => w.status == 'Đến hạn'),
      ...all.where((w) => w.status == 'Mới'),
      ...all.where((w) => w.status == 'Đã học'),
    ];
    state = ReviewSessionState(
      queue: prioritized,
      currentIndex: 0,
      isFlipped: false,
      ratedCount: 0,
      goodOrEasyCount: 0,
      startedAt: DateTime.now(),
      isCompleted: false,
      isSavingReview: false,
    );
  }

  void flipCard() {
    state = state.copyWith(isFlipped: !state.isFlipped);
  }

  Future<bool> rateCurrent(ReviewRating rating) async {
    final card = state.currentCard;
    if (card == null || state.isSavingReview) return false;
    state = state.copyWith(isSavingReview: true, clearError: true);
    try {
      final repo = await ref.read(learningRepositoryProvider.future);
      await repo.recordReview(
        eventId: newId(),
        cardId: card.id,
        quality: switch (rating) {
          ReviewRating.forgot => 0,
          ReviewRating.hard => 2,
          ReviewRating.good => 4,
          ReviewRating.easy => 5,
        },
        reviewedAt: DateTime.now(),
        timezone: ref.read(profileControllerProvider).timezone,
      );
    } on ArgumentError {
      state = state.copyWith(
        isSavingReview: false,
        errorMessage: 'Mức đánh giá hoặc thời điểm ôn tập không hợp lệ.',
      );
      return false;
    } on StateError {
      state = state.copyWith(
        isSavingReview: false,
        errorMessage: 'Không thể lưu lượt ôn cho thẻ này trên thiết bị.',
      );
      return false;
    } on DatabaseException {
      state = state.copyWith(
        isSavingReview: false,
        errorMessage: 'Không thể ghi lượt ôn vào cơ sở dữ liệu trên thiết bị.',
      );
      return false;
    }

    final nextIndex = state.currentIndex + 1;
    final nextRated = state.ratedCount + 1;
    final nextGood =
        (rating == ReviewRating.good || rating == ReviewRating.easy)
        ? state.goodOrEasyCount + 1
        : state.goodOrEasyCount;

    final done = nextIndex >= state.queue.length;
    state = state.copyWith(
      currentIndex: nextIndex,
      isFlipped: false,
      ratedCount: nextRated,
      goodOrEasyCount: nextGood,
      isCompleted: done,
      isSavingReview: false,
      clearError: true,
    );
    Future<void>.microtask(() async {
      await ref.read(progressControllerProvider.notifier).refreshLocal();
      await ref.read(progressControllerProvider.notifier).syncNow();
    });

    if (done) {
      await ref.read(vocabularyControllerProvider.notifier).load();
    }
    return done;
  }
}

final reviewControllerProvider =
    NotifierProvider<ReviewController, ReviewSessionState>(
      ReviewController.new,
    );
