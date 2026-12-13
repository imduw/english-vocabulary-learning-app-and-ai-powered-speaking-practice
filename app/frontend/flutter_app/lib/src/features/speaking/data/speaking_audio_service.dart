import 'package:flutter_tts/flutter_tts.dart';

abstract interface class SpeakingAudioService {
  Future<void> speak(String text, {required String language});
  Future<void> stopSpeaking();
}

class PlatformSpeakingAudioService implements SpeakingAudioService {
  PlatformSpeakingAudioService() : _tts = FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> speak(String text, {required String language}) async {
    await _tts.setLanguage(language);
    await _tts.setSpeechRate(0.45);
    await _tts.awaitSpeakCompletion(true);
    await _tts.speak(text);
  }

  @override
  Future<void> stopSpeaking() async {
    await _tts.stop();
  }
}
