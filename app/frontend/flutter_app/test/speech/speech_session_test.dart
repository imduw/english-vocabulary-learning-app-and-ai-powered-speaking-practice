import 'dart:async';

import 'package:flutter_app/src/features/speech/application/speech_messages.dart';
import 'package:flutter_app/src/features/speech/application/speech_session.dart';
import 'package:flutter_app/src/features/speech/domain/speech_models.dart';
import 'package:flutter_app/src/features/speech/platform/audio_capture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'speech_fakes.dart';

void main() {
  late FakePermission permission;
  late FakeCapture capture;
  late FakeTranscriber transcriber;

  setUp(() {
    permission = FakePermission();
    capture = FakeCapture();
    transcriber = FakeTranscriber();
  });

  SpeechSession session({
    TranscriberConnector? connect,
    SpeechSessionConfig config = const SpeechSessionConfig(),
  }) => SpeechSession(
    permission: permission,
    capture: capture,
    connect: connect ?? connectTo(transcriber),
    config: config,
  );

  void expectReleased() {
    expect(capture.recording, isFalse);
    expect(capture.hasListener, isFalse);
    expect(transcriber.closed, isTrue);
  }

  test('permission granted: records, streams partials and completes on manual stop', () async {
    final s = session();
    final phases = <SpeechPhase>[];
    s.snapshots.listen((v) {
      if (phases.isEmpty || phases.last != v.phase) phases.add(v.phase);
    });
    await s.start();
    capture.speak(500);
    transcriber.controller.add(const SttTranscript(interimText: 'I try'));
    expect(s.snapshot.transcript.fullText, 'I try');
    expect(s.snapshot.level, greaterThan(0));
    await s.stop();
    expect(phases, [
      SpeechPhase.requestingPermission,
      SpeechPhase.connecting,
      SpeechPhase.listening,
      SpeechPhase.finalizing,
      SpeechPhase.completed,
    ]);
    expect(
      s.snapshot.transcript.finalText,
      'I try to learn something new every day.',
    );
    expect(s.snapshot.transcript.confidence, 0.95);
    expect(s.snapshot.endReason, SpeechEndReason.manual);
    expect(s.snapshot.metrics.finalizeLatency, isNotNull);
    expect(s.snapshot.metrics.audioDuration, const Duration(milliseconds: 500));
    expect(transcriber.bytesSent, 16000);
    expectReleased();
  });

  test('converts a 48 kHz stereo device before sending', () async {
    capture.format = const CaptureFormat(sampleRate: 48000, channels: 2);
    final s = session();
    await s.start();
    // 100 ms of interleaved stereo.
    capture.audio(tone(200, rate: 48000));
    await s.stop();
    expect(transcriber.bytesSent, 1600 * 2);
  });

  for (final (status, code) in [
    (MicrophonePermissionStatus.denied, SpeechFailureCode.permissionDenied),
    (
      MicrophonePermissionStatus.permanentlyDenied,
      SpeechFailureCode.permissionPermanentlyDenied,
    ),
  ]) {
    test(
      'permission $status: nothing is recorded and guidance is shown',
      () async {
        permission.status = status;
        var connected = false;
        final s = session(
          connect: (l) async {
            connected = true;
            return TranscriberLease(
              transcriber,
              maxSession: const Duration(seconds: 30),
            );
          },
        );
        await s.start();
        expect(s.snapshot.failure, code);
        expect(speechFailureMessage(code), contains('micro'));
        expect(capture.calls, isNot(contains('start')));
        expect(connected, isFalse);
      },
    );
  }

  test('silence after speech finalizes automatically', () async {
    final s = session();
    await s.start();
    capture.speak(800);
    capture.speak(1900, amplitude: 0);
    await settle();
    expect(s.snapshot.phase, SpeechPhase.completed);
    expect(s.snapshot.endReason, SpeechEndReason.silence);
    expectReleased();
  });

  test('in a noisy room it finalizes when no new words arrive', () async {
    final s = session();
    await s.start();
    capture.speak(1000, amplitude: 3000);
    transcriber.controller.add(heard('hello', end: const Duration(seconds: 1)));
    capture.speak(3600, amplitude: 3000);
    await settle();
    expect(s.snapshot.phase, SpeechPhase.completed);
    expect(s.snapshot.endReason, SpeechEndReason.silence);
  });

  test('stops at the maximum duration', () async {
    final s = session(
      connect: connectTo(transcriber, max: const Duration(seconds: 2)),
    );
    await s.start();
    capture.speak(2000);
    await settle();
    expect(s.snapshot.endReason, SpeechEndReason.maxDuration);
  });

  test('silence with no words is reported as no speech', () async {
    final s = session();
    await s.start();
    capture.speak(6100, amplitude: 0);
    await settle();
    expect(s.snapshot.failure, SpeechFailureCode.noSpeech);
    expectReleased();
  });

  test('loud background produces a noise hint while listening', () async {
    final s = session();
    await s.start();
    capture.speak(1500, amplitude: 3000);
    expect(s.snapshot.issues, contains(AudioIssue.backgroundNoise));
    expect(audioIssueMessage(AudioIssue.backgroundNoise), contains('yên tĩnh'));
    await s.cancel();
  });

  test('empty audio: no frames at all, and an empty result', () async {
    final silent = session(
      config: const SpeechSessionConfig(
        firstAudioTimeout: Duration(milliseconds: 1),
      ),
    );
    await silent.start();
    capture.emit(CaptureData(pcmBytes(tone(0))));
    await settle();
    expect(silent.snapshot.failure, SpeechFailureCode.emptyAudio);

    transcriber = FakeTranscriber()..result = const SttTranscript();
    final stopped = session();
    await stopped.start();
    await stopped.stop();
    expect(stopped.snapshot.failure, SpeechFailureCode.emptyAudio);
  });

  test('invalid device format is rejected', () async {
    capture.format = const CaptureFormat(sampleRate: 4000, channels: 1);
    final s = session();
    await s.start();
    expect(s.snapshot.failure, SpeechFailureCode.unsupportedFormat);
    expectReleased();
  });

  test(
    'pause stops sending and keeps the connection; resume continues',
    () async {
      final s = session(
        config: const SpeechSessionConfig(
          keepAliveInterval: Duration(milliseconds: 1),
        ),
      );
      await s.start();
      capture.speak(200);
      await s.pause();
      final sent = transcriber.bytesSent;
      capture.speak(200);
      await settle();
      expect(transcriber.bytesSent, sent);
      expect(transcriber.keepAlives, greaterThan(0));
      await s.resume();
      capture.speak(200);
      expect(transcriber.bytesSent, sent * 2);
      await s.stop();
      expect(capture.calls, ['start', 'pause', 'resume', 'stop']);
    },
  );

  test(
    'network failure during recording releases everything and can be retried',
    () async {
      final s = session();
      await s.start();
      transcriber.controller.addError(
        const SpeechFailure(SpeechFailureCode.network),
      );
      await settle();
      expect(s.snapshot.failure, SpeechFailureCode.network);
      expectReleased();
      transcriber = FakeTranscriber();
      await s.start();
      expect(s.snapshot.phase, SpeechPhase.listening);
      await s.dispose();
    },
  );

  test('connection and final-result timeouts', () async {
    const fast = SpeechSessionConfig(
      connectTimeout: Duration(milliseconds: 1),
      finalizeTimeout: Duration(milliseconds: 1),
    );
    final never = Completer<TranscriberLease>();
    final connecting = session(connect: (_) => never.future, config: fast);
    await connecting.start();
    expect(connecting.snapshot.failure, SpeechFailureCode.timeout);
    // A connection that arrives late is closed, not leaked.
    never.complete(
      TranscriberLease(transcriber, maxSession: const Duration(seconds: 30)),
    );
    await settle();
    expect(transcriber.closed, isTrue);

    transcriber = FakeTranscriber()
      ..onFinish = () => Completer<SttTranscript>().future;
    final finishing = session(config: fast);
    await finishing.start();
    capture.speak(300);
    await finishing.stop();
    expect(finishing.snapshot.failure, SpeechFailureCode.timeout);
    expectReleased();
  });

  test('recorder errors and interruptions', () async {
    capture.startFailure = const SpeechFailure(
      SpeechFailureCode.recorderUnavailable,
    );
    final busy = session();
    await busy.start();
    expect(busy.snapshot.failure, SpeechFailureCode.recorderUnavailable);
    expect(transcriber.closed, isTrue);

    capture = FakeCapture();
    transcriber = FakeTranscriber();
    final interrupted = session();
    await interrupted.start();
    capture.speak(500);
    capture.emit(const CaptureInterrupted());
    await settle();
    expect(interrupted.snapshot.phase, SpeechPhase.completed);
    expect(interrupted.snapshot.endReason, SpeechEndReason.interrupted);
    expectReleased();
  });

  test('cancel while connecting never opens the microphone', () async {
    final pending = Completer<TranscriberLease>();
    final s = session(connect: (_) => pending.future);
    final starting = s.start();
    await settle();
    await s.stop();
    pending.complete(
      TranscriberLease(transcriber, maxSession: const Duration(seconds: 30)),
    );
    await starting;
    expect(s.snapshot.phase, SpeechPhase.idle);
    expect(capture.calls, isNot(contains('start')));
    expect(transcriber.closed, isTrue);
  });

  test(
    'a session that never recorded leaves the shared microphone alone',
    () async {
      final other = session();
      await other.cancel();
      await other.dispose();
      expect(capture.calls, isEmpty);
    },
  );

  test('dispose releases the microphone', () async {
    final s = session();
    await s.start();
    await s.dispose();
    expectReleased();
    await s.start();
    expect(capture.calls.where((c) => c == 'start').length, 1);
  });
}
