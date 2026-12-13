import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

abstract interface class SpeakingAudioService {
  Future<bool> initialize({
    required void Function(String) onResult,
    required void Function(String) onStatus,
    required void Function(String) onError,
  });

  Future<void> startListening();
  Future<void> stopListening();
  Future<void> speak(String text);
  Future<void> stopSpeaking();
}

class PlatformSpeakingAudioService implements SpeakingAudioService {
  PlatformSpeakingAudioService()
    : _speech = SpeechToText(),
      _tts = FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;
  bool _initialized = false;
  void Function(String)? _onResult;
  void Function(String)? _onStatus;
  void Function(String)? _onError;

  @override
  Future<bool> initialize({
    required void Function(String) onResult,
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    _onResult = onResult;
    _onStatus = onStatus;
    _onError = onError;
    if (_initialized) return true;

    _initialized = await _speech.initialize(
      onStatus: (status) => _onStatus?.call(status),
      onError: (error) => _onError?.call(error.errorMsg),
    );
    return _initialized;
  }

  @override
  Future<void> startListening() async {
    await _speech.listen(
      onResult: (result) => _onResult?.call(result.recognizedWords),
      listenOptions: SpeechListenOptions(
        localeId: 'en_US',
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 5),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> speak(String text) async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.awaitSpeakCompletion(true);
    await _tts.speak(text);
  }

  @override
  Future<void> stopSpeaking() async {
    await _tts.stop();
  }
}
