import 'dart:async';

import 'package:flutter/services.dart';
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

  test('plays the current sample sentence using the selected language', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [
        speakingAudioServiceProvider.overrideWithValue(audio),
        speechSessionFactoryProvider.overrideWithValue(_newSession),
      ],
    );
    addTearDown(container.dispose);

    await container.read(speakingControllerProvider.notifier).playSample();

    expect(audio.spokenTexts, [
      ('I try to learn something new every day.', 'en-US'),
    ]);
    expect(container.read(speakingControllerProvider).isSpeaking, isFalse);
  });

  test('does not overlap TTS playback with another playback or recording', () async {
    final audio = _FakeSpeakingAudioService()..speakGate = Completer<void>();
    final capture = FakeCapture();
    final container = ProviderContainer(
      overrides: [
        speakingAudioServiceProvider.overrideWithValue(audio),
        speechSessionFactoryProvider.overrideWithValue(
          () => _newSession(capture),
        ),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(speakingControllerProvider.notifier);
    final playback = controller.playSample();
    await settle();
    await controller.playSample();
    await controller.toggleRecording();

    expect(audio.spokenTexts, hasLength(1));
    expect(capture.calls, isEmpty);
    audio.speakGate!.complete();
    await playback;
  });

  test('stops TTS when releasing audio on navigation or app hide', () async {
    final audio = _FakeSpeakingAudioService()..speakGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        speakingAudioServiceProvider.overrideWithValue(audio),
        speechSessionFactoryProvider.overrideWithValue(_newSession),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(speakingControllerProvider.notifier);
    final playback = controller.playSample();
    await settle();
    await controller.releaseMicrophone();

    expect(audio.stopCalls, 1);
    expect(container.read(speakingControllerProvider).isSpeaking, isFalse);
    audio.speakGate!.complete();
    await playback;
  });

  test('surfaces TTS errors and clears its busy state', () async {
    final audio = _FakeSpeakingAudioService()
      ..speakError = PlatformException(code: 'tts_unavailable');
    final container = ProviderContainer(
      overrides: [
        speakingAudioServiceProvider.overrideWithValue(audio),
        speechSessionFactoryProvider.overrideWithValue(_newSession),
      ],
    );
    addTearDown(container.dispose);

    await container.read(speakingControllerProvider.notifier).playSample();
    final state = container.read(speakingControllerProvider);

    expect(state.errorMessage, contains('Không thể phát giọng nói'));
    expect(state.isSpeaking, isFalse);
  });
}

SpeechSession _newSession([FakeCapture? capture]) => SpeechSession(
  permission: FakePermission(),
  capture: capture ?? FakeCapture(),
  connect: connectTo(FakeTranscriber()),
);

class _FakeSpeakingAudioService implements SpeakingAudioService {
  final spokenTexts = <(String, String)>[];
  Completer<void>? speakGate;
  Object? speakError;
  int stopCalls = 0;

  @override
  Future<void> speak(String text, {required String language}) async {
    spokenTexts.add((text, language));
    if (speakError != null) throw speakError!;
    await speakGate?.future;
  }

  @override
  Future<void> stopSpeaking() async {
    stopCalls++;
  }
}
