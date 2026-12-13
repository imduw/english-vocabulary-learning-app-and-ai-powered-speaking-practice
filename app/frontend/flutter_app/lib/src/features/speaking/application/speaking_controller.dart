import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../speech/application/speech_providers.dart';
import '../../speech/application/speech_session.dart';
import '../../speech/domain/speech_models.dart';
import '../data/speaking_audio_service.dart';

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
    this.isSpeaking = false,
    this.errorMessage,
  });

  final String levelTag;
  final String promptSentence;
  final String language;
  final SpeechSnapshot speech;
  final bool isSpeaking;
  final String? errorMessage;

  bool get isRecording => speech.isRecording;

  bool get isInitializing =>
      speech.phase == SpeechPhase.requestingPermission ||
      speech.phase == SpeechPhase.connecting ||
      speech.phase == SpeechPhase.finalizing;

  bool get hasTranscript =>
      speech.phase == SpeechPhase.completed && transcript.trim().isNotEmpty;

  String get transcript => speech.transcript.fullText;

  List<String> get uncertainWords => [
    for (final word in speech.transcript.words)
      if (word.isUncertain) word.text,
  ];

  List<WordDiffToken> get wordDiffs {
    final targetWords = _words(promptSentence);
    final spokenWords = _words(transcript);
    final targetCount = targetWords.length;
    final spokenCount = spokenWords.length;
    final alignment = List.generate(
      targetCount + 1,
      (_) => List<int>.filled(spokenCount + 1, 0),
    );

    for (var targetIndex = targetCount - 1; targetIndex >= 0; targetIndex--) {
      for (var spokenIndex = spokenCount - 1; spokenIndex >= 0; spokenIndex--) {
        alignment[targetIndex][spokenIndex] =
            targetWords[targetIndex].toLowerCase() ==
                spokenWords[spokenIndex].toLowerCase()
            ? alignment[targetIndex + 1][spokenIndex + 1] + 1
            : _max(
                alignment[targetIndex + 1][spokenIndex],
                alignment[targetIndex][spokenIndex + 1],
              );
      }
    }

    final matchedTargetIndexes = <int>{};
    var targetIndex = 0;
    var spokenIndex = 0;
    while (targetIndex < targetCount && spokenIndex < spokenCount) {
      if (targetWords[targetIndex].toLowerCase() ==
          spokenWords[spokenIndex].toLowerCase()) {
        matchedTargetIndexes.add(targetIndex);
        targetIndex++;
        spokenIndex++;
      } else if (alignment[targetIndex + 1][spokenIndex] >=
          alignment[targetIndex][spokenIndex + 1]) {
        targetIndex++;
      } else {
        spokenIndex++;
      }
    }

    return [
      for (var index = 0; index < targetCount; index++)
        WordDiffToken(
          word: targetWords[index],
          matched: matchedTargetIndexes.contains(index),
        ),
    ];
  }

  int get scorePercent {
    final diffs = wordDiffs;
    if (diffs.isEmpty) return 0;
    return ((diffs.where((token) => token.matched).length / diffs.length) * 100)
        .round();
  }

  String get firstMissedWord {
    for (final token in wordDiffs) {
      if (!token.matched) return token.word;
    }
    return '';
  }

  SpeakingState copyWith({
    String? language,
    SpeechSnapshot? speech,
    bool? isSpeaking,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SpeakingState(
      levelTag: levelTag,
      promptSentence: promptSentence,
      language: language ?? this.language,
      speech: speech ?? this.speech,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  static List<String> _words(String text) => text
      .replaceAll('’', "'")
      .replaceAll(RegExp(r"[^\w']"), ' ')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();

  static int _max(int left, int right) => left > right ? left : right;
}

class SpeakingController extends Notifier<SpeakingState> {
  late SpeechSession _session;
  late SpeakingAudioService _audio;

  @override
  SpeakingState build() {
    _session = ref.watch(speechSessionFactoryProvider)();
    _audio = ref.read(speakingAudioServiceProvider);
    final subscription = _session.snapshots.listen(
      (speech) => state = state.copyWith(speech: speech),
    );
    ref.onDispose(() {
      unawaited(subscription.cancel());
      unawaited(_session.dispose());
    });
    return const SpeakingState();
  }

  Future<void> toggleRecording() {
    if (state.isSpeaking) return Future.value();
    return state.speech.isBusy
        ? _session.stop()
        : _session.start(language: state.language);
  }

  Future<void> togglePause() =>
      state.speech.phase == SpeechPhase.paused
          ? _session.resume()
          : _session.pause();

  Future<void> releaseMicrophone() async {
    if (!ref.mounted) return;
    try {
      if (_session.snapshot.isBusy) await _session.cancel();
    } finally {
      await _stopSpeakingSample();
    }
  }

  Future<void> openPermissionSettings() =>
      ref.read(microphonePermissionProvider).openSettings();

  void setLanguage(String language) {
    if (!state.speech.isBusy) {
      state = state.copyWith(language: language);
    }
  }

  Future<void> playSample() async {
    if (state.speech.isBusy || state.isSpeaking) return;
    state = state.copyWith(isSpeaking: true, clearError: true);
    try {
      await _audio.speak(state.promptSentence, language: state.language);
    } on PlatformException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(errorMessage: _platformErrorMessage(error));
      }
    } on MissingPluginException {
      if (ref.mounted) {
        state = state.copyWith(
          errorMessage: 'Nền tảng này chưa hỗ trợ phát giọng nói.',
        );
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isSpeaking: false);
    }
  }

  void resetSession() {
    unawaited(_session.cancel());
    if (state.isSpeaking) unawaited(_stopSpeakingSample());
  }

  Future<void> stopForNavigation() => releaseMicrophone();

  Future<void> _stopSpeakingSample() async {
    if (!ref.mounted || !state.isSpeaking) return;
    try {
      await _audio.stopSpeaking();
    } on PlatformException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(errorMessage: _platformErrorMessage(error));
      }
    } on MissingPluginException {
      if (ref.mounted) {
        state = state.copyWith(
          errorMessage: 'Nền tảng này chưa hỗ trợ phát giọng nói.',
        );
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isSpeaking: false);
    }
  }

  String _platformErrorMessage(PlatformException error) {
    final details = '${error.code} ${error.message ?? ''}'.toLowerCase();
    if (details.contains('permission')) {
      return 'Bạn chưa cấp quyền phát giọng nói trong cài đặt thiết bị.';
    }
    return 'Không thể phát giọng nói trên thiết bị này.';
  }
}

final speakingAudioServiceProvider = Provider<SpeakingAudioService>(
  (_) => PlatformSpeakingAudioService(),
);

final speakingControllerProvider =
    NotifierProvider<SpeakingController, SpeakingState>(SpeakingController.new);
