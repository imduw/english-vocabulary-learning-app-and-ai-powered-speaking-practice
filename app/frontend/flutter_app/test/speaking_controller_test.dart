import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/features/speaking/application/speaking_controller.dart';
import 'package:flutter_app/src/features/speaking/data/speaking_audio_service.dart';
import 'package:flutter_app/src/features/speech/application/speech_providers.dart';
import 'package:flutter_app/src/features/speech/application/speech_session.dart';
import 'package:flutter_app/src/features/speech/domain/speech_models.dart';

import 'speech/speech_fakes.dart';

void main() {
  test('scores recognized words in order, preserving repeated words', () {
    const state = SpeakingState(
      speech: SpeechSnapshot(
        phase: SpeechPhase.completed,
        transcript: SttTranscript(finalText: 'I try learn new every day'),
      ),
    );

    expect(state.scorePercent, 75);
    expect(state.firstMissedWord, 'to');

    const repeated = SpeakingState(
      speech: SpeechSnapshot(
        phase: SpeechPhase.completed,
        transcript: SttTranscript(
          finalText: 'I I try to learn something new every day',
        ),
      ),
    );
    expect(repeated.scorePercent, 100);

    const reordered = SpeakingState(
      speech: SpeechSnapshot(
        phase: SpeechPhase.completed,
        transcript: SttTranscript(
          finalText: 'something I try to learn new every day',
        ),
      ),
    );
    expect(reordered.scorePercent, 88);
  });

  test('plays the current sample sentence with TTS', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [
        speakingAudioServiceProvider.overrideWithValue(audio),
        speechSessionFactoryProvider.overrideWithValue(_newSession),
      ],
    );
    addTearDown(container.dispose);

    await container.read(speakingControllerProvider.notifier).playSample();

    expect(audio.spokenTexts, ['I try to learn something new every day.']);
    expect(container.read(speakingControllerProvider).isSpeaking, isFalse);
  });
}

SpeechSession _newSession() => SpeechSession(
  permission: FakePermission(),
  capture: FakeCapture(),
  connect: connectTo(FakeTranscriber()),
);

class _FakeSpeakingAudioService implements SpeakingAudioService {
  final spokenTexts = <String>[];

  @override
  Future<void> speak(String text) async {
    spokenTexts.add(text);
  }

  @override
  Future<void> stopSpeaking() async {}
}
