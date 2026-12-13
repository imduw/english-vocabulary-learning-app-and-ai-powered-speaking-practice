import 'dart:async';
import 'dart:typed_data';

import '../audio/pcm_normalizer.dart';
import '../audio/voice_activity.dart';
import '../data/live_transcriber.dart';
import '../domain/speech_models.dart';
import '../platform/audio_capture.dart';

/// A connected recognizer and the longest recording it allows.
class TranscriberLease {
  const TranscriberLease(this.transcriber, {required this.maxSession});

  final LiveTranscriber transcriber;
  final Duration maxSession;
}

typedef TranscriberConnector = Future<TranscriberLease> Function(
  String language,
);

class SpeechSessionConfig {
  const SpeechSessionConfig({
    this.voiceActivity = const VoiceActivityConfig(),
    this.connectTimeout = const Duration(seconds: 10),
    this.finalizeTimeout = const Duration(seconds: 5),
    this.firstAudioTimeout = const Duration(seconds: 3),
    this.maxPause = const Duration(seconds: 60),
    this.keepAliveInterval = const Duration(seconds: 4),
    this.noNewWordsTimeout = const Duration(milliseconds: 3500),
  });

  final VoiceActivityConfig voiceActivity;
  final Duration connectTimeout;
  final Duration finalizeTimeout;
  final Duration firstAudioTimeout;
  final Duration maxPause;
  final Duration keepAliveInterval;

  /// Backstop for noisy rooms where the level never drops: finalize when the
  /// recognizer has reported no further words for this much audio.
  final Duration noNewWordsTimeout;
}

/// Records one utterance at a time and streams it to a recognizer.
/// Pure Dart: the screen observes [snapshots] and calls the commands.
class SpeechSession {
  SpeechSession({
    required this.permission,
    required this.capture,
    required this.connect,
    this.config = const SpeechSessionConfig(),
  });

  final MicrophonePermission permission;
  final AudioCapture capture;
  final TranscriberConnector connect;
  final SpeechSessionConfig config;

  final _controller = StreamController<SpeechSnapshot>.broadcast(sync: true);
  SpeechSnapshot _snapshot = const SpeechSnapshot();

  // Bumped by every start/cancel so that late async results are ignored.
  int _generation = 0;
  LiveTranscriber? _transcriber;
  StreamSubscription<CaptureEvent>? _captureSubscription;
  StreamSubscription<SttTranscript>? _transcriptSubscription;
  PcmNormalizer? _normalizer;
  late VoiceActivityDetector _detector;
  Duration _maxDuration = const Duration(seconds: 30);
  bool _acceptingAudio = false;
  // Only the session that opened the shared microphone may close it.
  bool _captureOpen = false;
  Timer? _firstAudioTimer;
  Timer? _keepAliveTimer;
  Timer? _pauseTimer;

  final Stopwatch _sinceFirstAudio = Stopwatch();
  // (audio sent so far, wall time at which it was sent)
  final List<(Duration, Duration)> _sent = [];
  Duration? _firstPartialAfter;
  Duration _lagSum = Duration.zero;
  int _lagCount = 0;

  Stream<SpeechSnapshot> get snapshots => _controller.stream;
  SpeechSnapshot get snapshot => _snapshot;

  Future<void> start({String language = 'en-US'}) async {
    if (_snapshot.isBusy || _controller.isClosed) return;
    final generation = ++_generation;
    _resetMeasurements();
    _emit(const SpeechSnapshot(phase: SpeechPhase.requestingPermission));
    try {
      final status = await permission.request();
      if (generation != _generation) return;
      if (status != MicrophonePermissionStatus.granted) {
        throw SpeechFailure(
          status == MicrophonePermissionStatus.denied
              ? SpeechFailureCode.permissionDenied
              : SpeechFailureCode.permissionPermanentlyDenied,
        );
      }
      _emit(const SpeechSnapshot(phase: SpeechPhase.connecting));

      // Connect before recording so that no audio is lost or buffered.
      final pending = connect(language);
      final TranscriberLease lease;
      try {
        lease = await pending.timeout(config.connectTimeout);
      } on TimeoutException {
        unawaited(pending.then((l) => l.transcriber.close(), onError: (_) {}));
        rethrow;
      }
      if (generation != _generation) {
        await lease.transcriber.close();
        return;
      }
      _transcriber = lease.transcriber;
      _maxDuration = lease.maxSession;
      _transcriptSubscription = lease.transcriber.updates.listen(
        _onTranscript,
        onError: (Object error) => _fail(
          error is SpeechFailure ? error.code : SpeechFailureCode.network,
        ),
      );
      _captureSubscription = capture.events.listen(
        _onCapture,
        onError: (Object _) => _fail(SpeechFailureCode.recorderUnavailable),
      );
      _captureOpen = true;
      final format = await capture.start();
      if (generation != _generation) {
        _captureOpen = true;
        await _stopCapture();
        return;
      }
      if (!PcmNormalizer.isSupported(format.sampleRate, format.channels)) {
        throw const SpeechFailure(SpeechFailureCode.unsupportedFormat);
      }
      _normalizer = PcmNormalizer(
        sampleRate: format.sampleRate,
        channels: format.channels,
      );
      _acceptingAudio = true;
      _firstAudioTimer = Timer(
        config.firstAudioTimeout,
        () => _fail(SpeechFailureCode.emptyAudio),
      );
      _update(phase: SpeechPhase.listening);
    } on SpeechFailure catch (failure) {
      if (generation == _generation) await _fail(failure.code);
    } on TimeoutException {
      if (generation == _generation) await _fail(SpeechFailureCode.timeout);
    } catch (_) {
      if (generation == _generation) {
        await _fail(SpeechFailureCode.serviceUnavailable);
      }
    }
  }

  Future<void> pause() async {
    if (_snapshot.phase != SpeechPhase.listening) return;
    _acceptingAudio = false;
    _firstAudioTimer?.cancel();
    _update(phase: SpeechPhase.paused, level: 0);
    _keepAliveTimer = Timer.periodic(
      config.keepAliveInterval,
      (_) => _transcriber?.keepAlive(),
    );
    _pauseTimer = Timer(config.maxPause, stop);
    try {
      await capture.pause();
    } on SpeechFailure catch (failure) {
      await _fail(failure.code);
    }
  }

  Future<void> resume() async {
    if (_snapshot.phase != SpeechPhase.paused) return;
    _keepAliveTimer?.cancel();
    _pauseTimer?.cancel();
    try {
      await capture.resume();
    } on SpeechFailure catch (failure) {
      await _fail(failure.code);
      return;
    }
    if (_snapshot.phase != SpeechPhase.paused) return;
    _detector.resetSilence();
    _acceptingAudio = true;
    _update(phase: SpeechPhase.listening);
  }

  /// Ends the recording and waits for the final transcript.
  Future<void> stop({SpeechEndReason reason = SpeechEndReason.manual}) async {
    if (_snapshot.phase == SpeechPhase.requestingPermission ||
        _snapshot.phase == SpeechPhase.connecting) {
      return cancel();
    }
    if (!_snapshot.isRecording) return;
    final generation = _generation;
    final transcriber = _transcriber!;
    _cancelTimers();
    _update(phase: SpeechPhase.finalizing, level: 0, endReason: reason);
    final latency = Stopwatch()..start();
    await _stopCapture();
    if (generation != _generation) return;
    final tail = _normalizer?.flush();
    if (tail != null) _send(tail);
    try {
      final transcript = await transcriber.finish().timeout(
        config.finalizeTimeout,
      );
      if (generation != _generation) return;
      latency.stop();
      final metrics = _metrics(finalizeLatency: latency.elapsed);
      if (transcript.finalText.isEmpty) {
        await _fail(
          _sent.isEmpty
              ? SpeechFailureCode.emptyAudio
              : SpeechFailureCode.noSpeech,
        );
        return;
      }
      await _release();
      if (generation != _generation) return;
      _update(
        phase: SpeechPhase.completed,
        transcript: transcript,
        metrics: metrics,
      );
    } on SpeechFailure catch (failure) {
      if (generation == _generation) await _fail(failure.code);
    } on TimeoutException {
      if (generation == _generation) await _fail(SpeechFailureCode.timeout);
    }
  }

  /// Drops the recording and any result.
  Future<void> cancel() async {
    _generation++;
    await _release();
    _emit(const SpeechSnapshot());
  }

  Future<void> dispose() async {
    if (_controller.isClosed) return;
    await cancel();
    await _controller.close();
  }

  void _onCapture(CaptureEvent event) {
    switch (event) {
      case CaptureData(:final bytes):
        _onAudio(bytes);
      case CaptureInterrupted():
        if (_snapshot.isRecording) {
          unawaited(
            _detector.heardSpeech
                ? stop(reason: SpeechEndReason.interrupted)
                : _fail(SpeechFailureCode.interrupted),
          );
        }
      case CaptureError():
        unawaited(_fail(SpeechFailureCode.recorderUnavailable));
    }
  }

  void _onAudio(Uint8List bytes) {
    final normalizer = _normalizer;
    if (!_acceptingAudio || normalizer == null || bytes.isEmpty) return;
    _firstAudioTimer?.cancel();
    final pcm = normalizer.add(bytes);
    final event = _send(pcm);
    if (_snapshot.phase != SpeechPhase.listening) return;
    _update(level: _detector.level, issues: _detector.issues);

    final transcript = _snapshot.transcript;
    final lastWordEnd = transcript.lastWordEnd;
    if (_detector.elapsed >= _maxDuration) {
      unawaited(stop(reason: SpeechEndReason.maxDuration));
    } else if (event == VoiceActivityEvent.endOfSpeech ||
        (lastWordEnd != null &&
            _detector.elapsed - lastWordEnd >= config.noNewWordsTimeout)) {
      unawaited(stop(reason: SpeechEndReason.silence));
    } else if (event == VoiceActivityEvent.noSpeech &&
        transcript.fullText.isEmpty) {
      unawaited(_fail(SpeechFailureCode.noSpeech));
    }
  }

  VoiceActivityEvent _send(Int16List pcm) {
    if (pcm.isEmpty) return VoiceActivityEvent.none;
    if (!_sinceFirstAudio.isRunning) _sinceFirstAudio.start();
    final event = _detector.add(pcm);
    _transcriber?.sendAudio(PcmNormalizer.toBytes(pcm));
    _sent.add((_detector.elapsed, _sinceFirstAudio.elapsed));
    return event;
  }

  void _onTranscript(SttTranscript transcript) {
    if (transcript.fullText.isNotEmpty) {
      _firstPartialAfter ??= _sinceFirstAudio.elapsed;
      final end = transcript.lastWordEnd;
      if (end != null && _snapshot.phase == SpeechPhase.listening) {
        for (final (audio, wall) in _sent) {
          if (audio < end) continue;
          _lagSum += _sinceFirstAudio.elapsed - wall;
          _lagCount++;
          break;
        }
      }
    }
    _update(transcript: transcript);
  }

  SpeechMetrics _metrics({Duration? finalizeLatency}) => SpeechMetrics(
    audioDuration: _detector.elapsed,
    finalizeLatency: finalizeLatency,
    firstPartialAfter: _firstPartialAfter,
    averagePartialLag: _lagCount == 0 ? null : _lagSum ~/ _lagCount,
  );

  void _resetMeasurements() {
    _detector = VoiceActivityDetector(config.voiceActivity);
    _sinceFirstAudio
      ..stop()
      ..reset();
    _sent.clear();
    _firstPartialAfter = null;
    _lagSum = Duration.zero;
    _lagCount = 0;
  }

  Future<void> _fail(SpeechFailureCode code) async {
    if (_snapshot.phase == SpeechPhase.failed ||
        _snapshot.phase == SpeechPhase.idle) {
      return;
    }
    _generation++;
    final generation = _generation;
    final failed = SpeechSnapshot(
      phase: SpeechPhase.failed,
      transcript: _snapshot.transcript,
      issues: _detector.issues,
      failure: code,
      metrics: _metrics(),
    );
    // Release first so that a retry cannot collide with the old recorder.
    _emit(
      SpeechSnapshot(
        phase: SpeechPhase.finalizing,
        transcript: _snapshot.transcript,
      ),
    );
    await _release();
    if (generation == _generation) _emit(failed);
  }

  Future<void> _stopCapture() async {
    if (_captureOpen) {
      _captureOpen = false;
      try {
        await capture.stop();
      } on SpeechFailure {
        // Nothing left to release.
      }
    }
    _acceptingAudio = false;
    final subscription = _captureSubscription;
    _captureSubscription = null;
    // Not awaited: a cancelled listener receives nothing more either way.
    unawaited(subscription?.cancel());
  }

  Future<void> _release() async {
    _cancelTimers();
    _acceptingAudio = false;
    final transcriber = _transcriber;
    final updates = _transcriptSubscription;
    _transcriber = null;
    _transcriptSubscription = null;
    _normalizer = null;
    await _stopCapture();
    unawaited(updates?.cancel());
    await transcriber?.close();
  }

  void _cancelTimers() {
    _firstAudioTimer?.cancel();
    _keepAliveTimer?.cancel();
    _pauseTimer?.cancel();
  }

  void _update({
    SpeechPhase? phase,
    SttTranscript? transcript,
    double? level,
    Set<AudioIssue>? issues,
    SpeechEndReason? endReason,
    SpeechMetrics? metrics,
  }) {
    _emit(
      SpeechSnapshot(
        phase: phase ?? _snapshot.phase,
        transcript: transcript ?? _snapshot.transcript,
        level: level ?? _snapshot.level,
        issues: issues ?? _snapshot.issues,
        endReason: endReason ?? _snapshot.endReason,
        metrics: metrics ?? _snapshot.metrics,
      ),
    );
  }

  void _emit(SpeechSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_controller.isClosed) _controller.add(snapshot);
  }
}
