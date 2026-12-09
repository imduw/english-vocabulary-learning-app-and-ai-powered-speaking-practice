import 'package:flutter_riverpod/flutter_riverpod.dart';

class WordDiffToken {
  const WordDiffToken({required this.word, required this.matched});

  final String word;
  final bool matched;
}

class SpeakingState {
  const SpeakingState({
    this.levelTag = 'LEVEL A2 · DAILY LIFE',
    this.promptSentence = 'I try to learn something new every day.',
    this.isRecording = false,
    this.hasTranscript = false,
    this.transcript = '',
  });

  final String levelTag;
  final String promptSentence;
  final bool isRecording;
  final bool hasTranscript;
  final String transcript;

  List<WordDiffToken> get wordDiffs {
    final targetWords = promptSentence
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final spokenWords = transcript
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toSet();

    return targetWords.map((w) {
      final clean = w.toLowerCase();
      // In demo transcript, highlight "something" as needs-review if omitted
      final matched = spokenWords.contains(clean);
      return WordDiffToken(word: w, matched: matched);
    }).toList();
  }

  int get scorePercent {
    final diffs = wordDiffs;
    if (diffs.isEmpty) return 0;
    final matchedCount = diffs.where((d) => d.matched).length;
    return ((matchedCount / diffs.length) * 100).round();
  }

  String get firstMissedWord {
    for (final d in wordDiffs) {
      if (!d.matched) return d.word;
    }
    return '';
  }

  SpeakingState copyWith({
    bool? isRecording,
    bool? hasTranscript,
    String? transcript,
  }) {
    return SpeakingState(
      levelTag: levelTag,
      promptSentence: promptSentence,
      isRecording: isRecording ?? this.isRecording,
      hasTranscript: hasTranscript ?? this.hasTranscript,
      transcript: transcript ?? this.transcript,
    );
  }
}

class SpeakingController extends Notifier<SpeakingState> {
  @override
  SpeakingState build() => const SpeakingState();

  void toggleRecording() {
    if (!state.isRecording) {
      state = state.copyWith(isRecording: true);
    } else {
      // Stop recording: show transcript & reveal "Xem đánh giá" without auto-navigating
      state = state.copyWith(
        isRecording: false,
        hasTranscript: true,
        transcript: 'I try to learn new every day.',
      );
    }
  }

  void resetSession() {
    state = const SpeakingState();
  }
}

final speakingControllerProvider =
    NotifierProvider<SpeakingController, SpeakingState>(
  SpeakingController.new,
);

