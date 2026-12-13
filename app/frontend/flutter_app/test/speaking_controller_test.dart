import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/features/speaking/application/speaking_controller.dart';
import 'package:flutter_app/src/features/speaking/data/speaking_audio_service.dart';

void main() {
  test('scores recognized words in order, preserving repeated words', () {
    const state = SpeakingState(
      transcript: 'I try learn new every day',
      hasTranscript: true,
    );

    expect(state.scorePercent, 75);
    expect(state.firstMissedWord, 'to');

    const repeated = SpeakingState(
      promptSentence: 'I try to learn something new every day.',
      transcript: 'I I try to learn something new every day',
      hasTranscript: true,
    );
    expect(repeated.scorePercent, 100);

    const reordered = SpeakingState(
      promptSentence: 'I try to learn something new every day.',
      transcript: 'something I try to learn new every day',
      hasTranscript: true,
    );
    expect(reordered.scorePercent, 88);
  });

  test('starts speech recognition and accepts the final transcript', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);

    final controller = container.read(speakingControllerProvider.notifier);
    await controller.startRecording();
    expect(container.read(speakingControllerProvider).isRecording, isTrue);

    audio.emitResult('I try to learn something new every day.');
    await controller.stopRecording();

    final state = container.read(speakingControllerProvider);
    expect(state.isRecording, isFalse);
    expect(state.hasTranscript, isTrue);
    expect(state.scorePercent, 100);
  });

  test('shows a useful error when recognition is unavailable', () async {
    final audio = _FakeSpeakingAudioService(available: false);
    final container = ProviderContainer(
      overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);

    await container.read(speakingControllerProvider.notifier).startRecording();

    final state = container.read(speakingControllerProvider);
    expect(state.isInitializing, isFalse);
    expect(state.isRecording, isFalse);
    expect(state.errorMessage, contains('khởi tạo nhận dạng'));
  });

  test(
    'reports microphone permission errors without exposing feedback',
    () async {
      final audio = _FakeSpeakingAudioService();
      final container = ProviderContainer(
        overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
      );
      addTearDown(container.dispose);

      await container
          .read(speakingControllerProvider.notifier)
          .startRecording();
      audio.emitError('error_permission');

      final state = container.read(speakingControllerProvider);
      expect(state.isRecording, isFalse);
      expect(state.hasTranscript, isFalse);
      expect(state.errorMessage, contains('chưa cấp quyền microphone'));
    },
  );

  test('plays the current sample sentence with TTS', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);

    await container.read(speakingControllerProvider.notifier).playSample();

    expect(audio.spokenTexts, ['I try to learn something new every day.']);
    expect(container.read(speakingControllerProvider).isSpeaking, isFalse);
  });

  test('stops active recognition before leaving the speaking screen', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);

    final controller = container.read(speakingControllerProvider.notifier);
    await controller.startRecording();
    await controller.stopForNavigation();

    expect(audio.stopCount, 1);
    expect(container.read(speakingControllerProvider).isRecording, isFalse);
    expect(container.read(speakingControllerProvider).isInitializing, isFalse);
  });

  test('does not expose feedback when no speech was recognized', () async {
    final audio = _FakeSpeakingAudioService();
    final container = ProviderContainer(
      overrides: [speakingAudioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);

    final controller = container.read(speakingControllerProvider.notifier);
    await controller.startRecording();
    await controller.stopRecording();

    final state = container.read(speakingControllerProvider);
    expect(state.hasTranscript, isFalse);
    expect(state.errorMessage, contains('Chưa nhận diện được'));
  });
}

class _FakeSpeakingAudioService implements SpeakingAudioService {
  _FakeSpeakingAudioService({this.available = true});

  final bool available;
  final spokenTexts = <String>[];
  int stopCount = 0;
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
    return available;
  }

  @override
  Future<void> startListening() async {
    _onStatus?.call('listening');
  }

  @override
  Future<void> stopListening() async {
    stopCount++;
    _onStatus?.call('notListening');
  }

  @override
  Future<void> speak(String text) async {
    spokenTexts.add(text);
  }

  @override
  Future<void> stopSpeaking() async {}

  void emitResult(String result) => _onResult?.call(result);

  void emitError(String error) => _onError?.call(error);
}
