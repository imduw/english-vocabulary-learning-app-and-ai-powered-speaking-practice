/// Speech-to-Text domain types. Pure Dart so every feature (speaking practice,
/// later AI role-play) can reuse them without depending on Flutter or a provider.
library;

enum SpeechPhase {
  idle,
  requestingPermission,
  connecting,
  listening,
  paused,
  finalizing,
  completed,
  failed,
}

enum SpeechFailureCode {
  permissionDenied,
  permissionPermanentlyDenied,
  unsupported,
  recorderUnavailable,
  interrupted,
  unsupportedFormat,
  emptyAudio,
  noSpeech,
  network,
  timeout,
  unauthenticated,
  rateLimited,
  notConfigured,
  credentialsRejected,
  providerNetwork,
  providerRateLimited,
  providerInvalidResponse,
  providerUnavailable,
  serviceUnavailable,
  invalidResponse,
}

class SpeechFailure implements Exception {
  const SpeechFailure(this.code);

  final SpeechFailureCode code;

  @override
  String toString() => 'SpeechFailure(${code.name})';
}

/// Why a recording was finalized.
enum SpeechEndReason { manual, silence, maxDuration, interrupted }

/// Level-based hints only. They cannot tell noise from other sounds.
enum AudioIssue { backgroundNoise, tooQuiet, clipping }

class SttWord {
  const SttWord({
    required this.text,
    required this.start,
    required this.end,
    this.confidence,
  });

  /// Below this the recognizer was unsure which word it heard. This is NOT a
  /// pronunciation score.
  static const double uncertainBelow = 0.6;

  final String text;
  final Duration start;
  final Duration end;
  final double? confidence;

  bool get isUncertain => confidence != null && confidence! < uncertainBelow;
}

class SttTranscript {
  const SttTranscript({
    this.finalText = '',
    this.interimText = '',
    this.words = const [],
    this.interimWords = const [],
    this.confidence,
  });

  /// Text the recognizer will not revise any more.
  final String finalText;

  /// Current guess for the audio after [finalText]; it may still change.
  final String interimText;
  final List<SttWord> words;
  final List<SttWord> interimWords;

  /// Utterance confidence of the final part, when the provider reports one.
  final double? confidence;

  String get fullText =>
      [finalText, interimText].where((t) => t.isNotEmpty).join(' ');

  Duration? get lastWordEnd {
    if (interimWords.isNotEmpty) return interimWords.last.end;
    return words.isEmpty ? null : words.last.end;
  }
}

class SpeechMetrics {
  const SpeechMetrics({
    this.audioDuration = Duration.zero,
    this.finalizeLatency,
    this.firstPartialAfter,
    this.averagePartialLag,
  });

  final Duration audioDuration;

  /// Time from the end of capture until the final transcript arrived.
  final Duration? finalizeLatency;

  /// Time from the first audio chunk until the first partial text.
  final Duration? firstPartialAfter;

  /// Average delay between sending a piece of audio and receiving its text.
  final Duration? averagePartialLag;
}

class SpeechSnapshot {
  const SpeechSnapshot({
    this.phase = SpeechPhase.idle,
    this.transcript = const SttTranscript(),
    this.level = 0,
    this.issues = const {},
    this.failure,
    this.endReason,
    this.metrics = const SpeechMetrics(),
  });

  final SpeechPhase phase;
  final SttTranscript transcript;

  /// Input level from 0 to 1, for the recording indicator.
  final double level;
  final Set<AudioIssue> issues;
  final SpeechFailureCode? failure;
  final SpeechEndReason? endReason;
  final SpeechMetrics metrics;

  bool get isRecording =>
      phase == SpeechPhase.listening || phase == SpeechPhase.paused;

  bool get isBusy =>
      isRecording ||
      phase == SpeechPhase.requestingPermission ||
      phase == SpeechPhase.connecting ||
      phase == SpeechPhase.finalizing;
}
