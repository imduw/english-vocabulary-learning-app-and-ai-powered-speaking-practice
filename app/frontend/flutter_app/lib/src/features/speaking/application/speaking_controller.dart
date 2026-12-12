import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../speech/application/speech_providers.dart';
import '../../speech/application/speech_session.dart';
import '../../speech/domain/speech_models.dart';

class WordDiffToken {
  const WordDiffToken({required this.word, required this.matched});

  final String word;
  final bool matched;
}

class SpeakingState {
  const SpeakingState({
    this.levelTag = 'LEVEL A2 · DAILY LIFE',
    this.promptSentence = 'I try to learn something new every day.',
    this.language = 'en-US',
    this.speech = const SpeechSnapshot(),
  });

  final String levelTag;
  final String promptSentence;
  final String language;
  final SpeechSnapshot speech;

  bool get isRecording => speech.isRecording;

  bool get hasTranscript =>
      speech.phase == SpeechPhase.completed && transcript.isNotEmpty;

  String get transcript => speech.transcript.fullText;

  /// Recognized words the recognizer itself was unsure about.
  List<String> get uncertainWords => [
        for (final word in speech.transcript.words)
          if (word.isUncertain) word.text,
      ];

  static List<String> _words(String text) => text
      .replaceAll('’', "'")
      .replaceAll(RegExp(r"[^\w\s']"), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();

  /// Which target words appear in the recognized text (content match only).
  List<WordDiffToken> get wordDiffs {
    final spoken = _words(transcript.toLowerCase()).toSet();
    return _words(promptSentence)
        .map((w) =>
            WordDiffToken(word: w, matched: spoken.contains(w.toLowerCase())))
        .toList();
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

  SpeakingState copyWith({String? language, SpeechSnapshot? speech}) {
    return SpeakingState(
      levelTag: levelTag,
      promptSentence: promptSentence,
      language: language ?? this.language,
      speech: speech ?? this.speech,
    );
  }
}

class SpeakingController extends Notifier<SpeakingState> {
  late SpeechSession _session;

  @override
  SpeakingState build() {
    final session = ref.watch(speechSessionFactoryProvider)();
    final subscription = session.snapshots.listen(
      (speech) => state = state.copyWith(speech: speech),
    );
    ref.onDispose(() {
      unawaited(subscription.cancel());
      unawaited(session.dispose());
    });
    _session = session;
    return const SpeakingState();
  }

  Future<void> toggleRecording() => state.speech.isBusy
      ? _session.stop()
      : _session.start(language: state.language);

  Future<void> togglePause() =>
      state.speech.phase == SpeechPhase.paused
          ? _session.resume()
          : _session.pause();

  /// Called when the screen or app goes away: never keep the microphone open.
  Future<void> releaseMicrophone() =>
      ref.mounted && state.speech.isBusy ? _session.cancel() : Future.value();

  Future<void> openPermissionSettings() =>
      ref.read(microphonePermissionProvider).openSettings();

  void setLanguage(String language) {
    if (!state.speech.isBusy) state = state.copyWith(language: language);
  }

  void resetSession() {
    unawaited(_session.cancel());
  }
}

final speakingControllerProvider =
    NotifierProvider<SpeakingController, SpeakingState>(
  SpeakingController.new,
);
