import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_app/src/features/speech/application/speech_session.dart';
import 'package:flutter_app/src/features/speech/audio/pcm_normalizer.dart';
import 'package:flutter_app/src/features/speech/data/live_transcriber.dart';
import 'package:flutter_app/src/features/speech/domain/speech_models.dart';
import 'package:flutter_app/src/features/speech/platform/audio_capture.dart';

/// 16-bit samples of a sine tone; amplitude 0 is digital silence.
Int16List tone(
  int milliseconds, {
  int amplitude = 6000,
  int rate = 16000,
  double hz = 440,
}) => Int16List.fromList([
  for (var i = 0; i < rate * milliseconds ~/ 1000; i++)
    (amplitude * math.sin(2 * math.pi * hz * i / rate)).round(),
]);

Uint8List pcmBytes(Int16List samples) => PcmNormalizer.toBytes(samples);

class FakePermission implements MicrophonePermission {
  FakePermission([this.status = MicrophonePermissionStatus.granted]);
  MicrophonePermissionStatus status;
  int settingsOpened = 0;

  @override
  Future<MicrophonePermissionStatus> request() async => status;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class FakeCapture implements AudioCapture {
  FakeCapture({
    this.format = const CaptureFormat(sampleRate: 16000, channels: 1),
  });

  CaptureFormat format;
  SpeechFailure? startFailure;
  final List<String> calls = [];
  bool recording = false;
  StreamController<CaptureEvent> _events = StreamController.broadcast(
    sync: true,
  );

  @override
  Stream<CaptureEvent> get events {
    if (_events.isClosed) _events = StreamController.broadcast(sync: true);
    return _events.stream;
  }

  bool get hasListener => _events.hasListener;
  void emit(CaptureEvent event) => _events.add(event);
  void audio(Int16List samples) => emit(CaptureData(pcmBytes(samples)));

  /// Feeds 100 ms chunks, like the Android reader does.
  void speak(int milliseconds, {int amplitude = 6000}) {
    for (var sent = 0; sent < milliseconds; sent += 100) {
      audio(tone(100, amplitude: amplitude));
    }
  }

  @override
  Future<CaptureFormat> start() async {
    calls.add('start');
    if (startFailure != null) throw startFailure!;
    recording = true;
    return format;
  }

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> stop() async {
    calls.add('stop');
    recording = false;
  }
}

class FakeTranscriber implements LiveTranscriber {
  final controller = StreamController<SttTranscript>.broadcast(sync: true);
  int bytesSent = 0;
  int keepAlives = 0;
  bool closed = false;
  SttTranscript result = heard('I try to learn something new every day.');
  Future<SttTranscript> Function()? onFinish;

  @override
  Stream<SttTranscript> get updates => controller.stream;

  @override
  void sendAudio(Uint8List pcm) => bytesSent += pcm.length;

  @override
  void keepAlive() => keepAlives++;

  @override
  Future<SttTranscript> finish() => onFinish?.call() ?? Future.value(result);

  @override
  Future<void> close() async => closed = true;
}

SttTranscript heard(
  String text, {
  double confidence = 0.95,
  Duration end = const Duration(seconds: 1),
}) => SttTranscript(
  finalText: text,
  confidence: confidence,
  words: [
    for (final word in text.split(' ').where((w) => w.isNotEmpty))
      SttWord(
        text: word,
        start: Duration.zero,
        end: end,
        confidence: confidence,
      ),
  ],
);

TranscriberConnector connectTo(
  FakeTranscriber transcriber, {
  Duration max = const Duration(seconds: 30),
}) =>
    (language) async => TranscriberLease(transcriber, maxSession: max);

/// Lets pending futures run.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));
