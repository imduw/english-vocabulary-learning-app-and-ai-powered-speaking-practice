import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/speech_models.dart';

class VoiceActivityConfig {
  const VoiceActivityConfig({
    this.silenceTimeout = const Duration(milliseconds: 1800),
    this.noSpeechTimeout = const Duration(seconds: 6),
    this.speechMarginDb = 10,
    this.minSpeechDb = -50,
  });

  /// Silence after speech that ends the recording. Long enough for the pauses
  /// a learner makes between words.
  final Duration silenceTimeout;
  final Duration noSpeechTimeout;

  /// How far above the estimated noise floor a frame must be to count.
  final double speechMarginDb;
  final double minSpeechDb;
}

enum VoiceActivityEvent { none, endOfSpeech, noSpeech }

/// Energy-based voice activity detection with an adaptive noise floor, plus
/// level statistics for user guidance. Time is measured in audio samples.
/// It measures loudness only: it cannot separate speech from loud noise.
class VoiceActivityDetector {
  VoiceActivityDetector([this.config = const VoiceActivityConfig()]);

  final VoiceActivityConfig config;

  static const int _frameSize = 320; // 20 ms at 16 kHz
  static const int _frameMs = 20;

  final List<int> _frame = [];
  final List<double> _levels = [];
  double? _floor;
  int _loudRun = 0;
  int _silentMs = 0;
  int _elapsedMs = 0;
  int _clipped = 0;
  int _samples = 0;
  bool _heardSpeech = false;
  double _level = 0;

  bool get heardSpeech => _heardSpeech;
  Duration get elapsed => Duration(microseconds: _samples * 1000000 ~/ 16000);
  double get level => _level;

  /// Forget the current silence run, e.g. after resuming from a pause.
  void resetSilence() {
    _silentMs = 0;
    _loudRun = 0;
  }

  VoiceActivityEvent add(Int16List samples) {
    var event = VoiceActivityEvent.none;
    _samples += samples.length;
    for (final sample in samples) {
      if (sample.abs() >= 32000) _clipped++;
      _frame.add(sample);
      if (_frame.length < _frameSize) continue;
      final result = _process(_frameDb());
      if (result != VoiceActivityEvent.none) event = result;
      _frame.clear();
    }
    return event;
  }

  double _frameDb() {
    var sum = 0.0;
    for (final s in _frame) {
      sum += s * s;
    }
    final rms = math.sqrt(sum / _frame.length) / 32768;
    return rms <= 0.00001 ? -100 : 20 * math.log(rms) / math.ln10;
  }

  VoiceActivityEvent _process(double db) {
    _elapsedMs += _frameMs;
    _levels.add(db);
    _level = ((db + 60) / 50).clamp(0.0, 1.0);
    // Falls immediately, rises by 3 dB per second.
    var floor = _floor ?? math.min(db, -40.0);
    floor = db < floor ? db : math.min(db, floor + 0.06);
    _floor = floor;

    final threshold = math.max(
      floor + config.speechMarginDb,
      config.minSpeechDb,
    );
    _loudRun = db > threshold ? _loudRun + 1 : 0;
    if (_loudRun >= 3) {
      _heardSpeech = true;
      _silentMs = 0;
    } else {
      _silentMs += _frameMs;
    }
    if (_heardSpeech && _silentMs >= config.silenceTimeout.inMilliseconds) {
      return VoiceActivityEvent.endOfSpeech;
    }
    if (!_heardSpeech && _elapsedMs >= config.noSpeechTimeout.inMilliseconds) {
      return VoiceActivityEvent.noSpeech;
    }
    return VoiceActivityEvent.none;
  }

  /// Hints derived from input levels. Levels are not calibrated across devices.
  Set<AudioIssue> get issues {
    final found = <AudioIssue>{};
    if (_samples > 0 && _clipped / _samples > 0.005) {
      found.add(AudioIssue.clipping);
    }
    if (_levels.length < 25) return found;
    final sorted = [..._levels]..sort();
    final floor = sorted[(sorted.length * 0.1).floor()];
    final loud = sorted[(sorted.length * 0.9).floor()];
    if (floor > -38 || (_heardSpeech && floor > -55 && loud - floor < 12)) {
      found.add(AudioIssue.backgroundNoise);
    } else if (loud < -38) {
      found.add(AudioIssue.tooQuiet);
    }
    return found;
  }
}
