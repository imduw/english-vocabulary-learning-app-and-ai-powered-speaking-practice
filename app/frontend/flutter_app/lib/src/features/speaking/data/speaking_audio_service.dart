import 'package:flutter_tts/flutter_tts.dart';

abstract interface class SpeakingAudioService {
  Future<void> speak(String text);
  Future<void> stopSpeaking();
}

class PlatformSpeakingAudioService implements SpeakingAudioService {
  PlatformSpeakingAudioService() : _tts = FlutterTts();

  final FlutterTts _tts;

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
