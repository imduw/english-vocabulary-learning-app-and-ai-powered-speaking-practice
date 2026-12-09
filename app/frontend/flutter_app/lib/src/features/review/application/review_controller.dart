import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../vocabulary/application/vocabulary_controller.dart';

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
  });

  final List<VocabCardItem> queue;
  final int currentIndex;
  final bool isFlipped;
  final int ratedCount;
  final int goodOrEasyCount;
  final DateTime? startedAt;
  final bool isCompleted;

  int get total => queue.length;
  VocabCardItem? get currentCard =>
      currentIndex < queue.length ? queue[currentIndex] : null;
  double get progress => total == 0 ? 0 : (currentIndex / total).clamp(0.0, 1.0);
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
  }) {
    return ReviewSessionState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isFlipped: isFlipped ?? this.isFlipped,
      ratedCount: ratedCount ?? this.ratedCount,
      goodOrEasyCount: goodOrEasyCount ?? this.goodOrEasyCount,
      startedAt: startedAt ?? this.startedAt,
      isCompleted: isCompleted ?? this.isCompleted,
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
    );
  }

  void flipCard() {
    state = state.copyWith(isFlipped: !state.isFlipped);
  }

  Future<bool> rateCurrent(ReviewRating rating) async {
    final card = state.currentCard;
    if (card == null) return false;

    final newTag = (rating == ReviewRating.good || rating == ReviewRating.easy)
        ? 'Đã học'
        : 'Đến hạn';
    try {
      final repo = await ref.read(learningRepositoryProvider.future);
      await repo.update('card', card.id, {
        'tags': [newTag],
      });
    } catch (_) {
      // Keep session responsive offline even if update fails
    }

    final nextIndex = state.currentIndex + 1;
    final nextRated = state.ratedCount + 1;
    final nextGood = (rating == ReviewRating.good || rating == ReviewRating.easy)
        ? state.goodOrEasyCount + 1
        : state.goodOrEasyCount;

    final done = nextIndex >= state.queue.length;
    state = state.copyWith(
      currentIndex: nextIndex,
      isFlipped: false,
      ratedCount: nextRated,
      goodOrEasyCount: nextGood,
      isCompleted: done,
    );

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

