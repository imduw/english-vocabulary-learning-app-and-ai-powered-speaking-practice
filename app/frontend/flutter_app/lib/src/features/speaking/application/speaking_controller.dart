import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    this.isRecording = false,
    this.isInitializing = false,
    this.isSpeaking = false,
    this.hasTranscript = false,
    this.transcript = '',
    this.errorMessage,
  });

  final String levelTag;
  final String promptSentence;
  final bool isRecording;
  final bool isInitializing;
  final bool isSpeaking;
  final bool hasTranscript;
  final String transcript;
  final String? errorMessage;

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
    bool? isRecording,
    bool? isInitializing,
    bool? isSpeaking,
    bool? hasTranscript,
    String? transcript,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SpeakingState(
      levelTag: levelTag,
      promptSentence: promptSentence,
      isRecording: isRecording ?? this.isRecording,
      isInitializing: isInitializing ?? this.isInitializing,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      hasTranscript: hasTranscript ?? this.hasTranscript,
      transcript: transcript ?? this.transcript,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  static List<String> _words(String text) => text
      .replaceAll(RegExp(r'[^\w\s]'), '')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();

  static int _max(int left, int right) => left > right ? left : right;
}

final speakingAudioServiceProvider = Provider<SpeakingAudioService>(
  (ref) => PlatformSpeakingAudioService(),
);

class SpeakingController extends Notifier<SpeakingState> {
  late SpeakingAudioService _audio;
  int _sessionId = 0;
  bool _stoppingForNavigation = false;

  @override
  SpeakingState build() {
    _audio = ref.read(speakingAudioServiceProvider);
    return const SpeakingState();
  }

  Future<void> toggleRecording() async {
    if (state.isRecording) {
      await stopRecording();
    } else {
      await startRecording();
    }
  }

  Future<void> startRecording() async {
    final sessionId = ++_sessionId;
    state = state.copyWith(
      isInitializing: true,
      isRecording: false,
      hasTranscript: false,
      transcript: '',
      clearError: true,
    );

    try {
      final available = await _audio.initialize(
        onResult: (transcript) {
          if (sessionId == _sessionId) _handleTranscript(transcript);
        },
        onStatus: (status) {
          if (sessionId == _sessionId) _handleStatus(status);
        },
        onError: (error) {
          if (sessionId == _sessionId) _handleSpeechError(error);
        },
      );
      if (sessionId != _sessionId) return;
      if (!available) {
        state = state.copyWith(
          isInitializing: false,
          errorMessage: 'Không thể khởi tạo nhận dạng giọng nói. Hãy kiểm tra quyền microphone và dịch vụ giọng nói trên thiết bị.',
        );
        return;
      }

      state = state.copyWith(isInitializing: false, isRecording: true);
      await _audio.startListening();
    } on PlatformException catch (error) {
      if (sessionId == _sessionId) {
        state = state.copyWith(
          isInitializing: false,
          isRecording: false,
          errorMessage: _platformErrorMessage(error),
        );
      }
    } on MissingPluginException {
      if (sessionId == _sessionId) {
        state = state.copyWith(
          isInitializing: false,
          isRecording: false,
          errorMessage:
              'Nền tảng này chưa hỗ trợ nhận dạng giọng nói hoặc microphone.',
        );
      }
    }
  }

  Future<void> stopRecording() async {
    if (!state.isRecording) return;
    try {
      await _audio.stopListening();
      state = state.copyWith(
        isRecording: false,
        hasTranscript: state.transcript.trim().isNotEmpty,
      );
      if (!state.hasTranscript) {
        state = state.copyWith(
          errorMessage: 'Chưa nhận diện được lời nói. Hãy thử nói lại rõ hơn.',
        );
      }
    } on PlatformException catch (error) {
      state = state.copyWith(
        isRecording: false,
        errorMessage: _platformErrorMessage(error),
      );
    } on MissingPluginException {
      state = state.copyWith(
        isRecording: false,
        errorMessage:
            'Nền tảng này chưa hỗ trợ nhận dạng giọng nói hoặc microphone.',
      );
    }
  }

  Future<void> playSample() async {
    state = state.copyWith(isSpeaking: true, clearError: true);
    try {
      await _audio.speak(state.promptSentence);
    } on PlatformException catch (error) {
      state = state.copyWith(errorMessage: _platformErrorMessage(error));
    } on MissingPluginException {
      state = state.copyWith(
        errorMessage: 'Nền tảng này chưa hỗ trợ phát giọng nói.',
      );
    } finally {
      state = state.copyWith(isSpeaking: false);
    }
  }

  void resetSession() {
    ++_sessionId;
    state = const SpeakingState();
  }

  Future<void> stopForNavigation() async {
    if (_stoppingForNavigation) return;
    _stoppingForNavigation = true;
    try {
      if (state.isInitializing) {
        ++_sessionId;
        state = state.copyWith(isInitializing: false);
      }
      if (state.isRecording) await stopRecording();
      ++_sessionId;
      if (state.isSpeaking) {
        try {
          await _audio.stopSpeaking();
        } on PlatformException catch (error) {
          state = state.copyWith(errorMessage: _platformErrorMessage(error));
        } on MissingPluginException {
          state = state.copyWith(
            errorMessage: 'Nền tảng này chưa hỗ trợ phát giọng nói.',
          );
        } finally {
          state = state.copyWith(isSpeaking: false);
        }
      }
    } finally {
      _stoppingForNavigation = false;
    }
  }

  void _handleTranscript(String transcript) {
    state = state.copyWith(
      transcript: transcript,
      hasTranscript: !state.isRecording && transcript.trim().isNotEmpty,
    );
  }

  void _handleStatus(String status) {
    if (status != 'done' && status != 'notListening') return;
    final hasTranscript = state.transcript.trim().isNotEmpty;
    state = state.copyWith(
      isInitializing: false,
      isRecording: false,
      hasTranscript: hasTranscript,
      errorMessage: hasTranscript
          ? null
          : 'Chưa nhận diện được lời nói. Hãy thử nói lại rõ hơn.',
      clearError: hasTranscript,
    );
  }

  void _handleSpeechError(String error) {
    state = state.copyWith(
      isInitializing: false,
      isRecording: false,
      hasTranscript: state.transcript.trim().isNotEmpty,
      errorMessage: _speechErrorMessage(error),
    );
  }

  String _platformErrorMessage(PlatformException error) {
    return _speechErrorMessage('${error.code} ${error.message ?? ''}');
  }

  String _speechErrorMessage(String error) {
    final normalized = error.toLowerCase();
    if (normalized.contains('permission')) {
      return 'Bạn chưa cấp quyền microphone. Hãy bật quyền trong cài đặt thiết bị rồi thử lại.';
    }
    if (normalized.contains('network')) {
      return 'Dịch vụ nhận dạng giọng nói không kết nối được. Hãy kiểm tra mạng và thử lại.';
    }
    if (normalized.contains('no_match') ||
        normalized.contains('no match') ||
        normalized.contains('speech_timeout')) {
      return 'Chưa nhận diện được lời nói. Hãy thử nói lại rõ hơn.';
    }
    return 'Nhận dạng giọng nói gặp lỗi: $error';
  }
}

final speakingControllerProvider =
    NotifierProvider<SpeakingController, SpeakingState>(SpeakingController.new);
