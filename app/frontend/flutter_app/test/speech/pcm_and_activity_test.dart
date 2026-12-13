import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_app/src/features/speech/audio/pcm_normalizer.dart';
import 'package:flutter_app/src/features/speech/audio/voice_activity.dart';
import 'package:flutter_app/src/features/speech/domain/speech_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'speech_fakes.dart';

double rms(Int16List s) =>
    math.sqrt(s.fold<double>(0, (sum, v) => sum + v * v) / s.length);

Int16List convert(
  Uint8List input,
  int rate,
  int channels, {
  int chunk = 1 << 30,
}) {
  final normalizer = PcmNormalizer(sampleRate: rate, channels: channels);
  final out = <int>[];
  for (var at = 0; at < input.length; at += chunk) {
    out.addAll(
      normalizer.add(
        Uint8List.sublistView(input, at, math.min(input.length, at + chunk)),
      ),
    );
  }
  out.addAll(normalizer.flush());
  return Int16List.fromList(out);
}

void main() {
  group('audio format', () {
    test('16 kHz mono passes through unchanged', () {
      final input = tone(100);
      expect(convert(pcmBytes(input), 16000, 1), orderedEquals(input));
    });

    test('44.1 and 48 kHz become 16 kHz with the same duration and level', () {
      for (final rate in [44100, 48000]) {
        final out = convert(pcmBytes(tone(1000, rate: rate)), rate, 1);
        expect(out.length, 16000, reason: '$rate');
        expect(rms(out), closeTo(6000 / math.sqrt2, 120), reason: '$rate');
        // A 440 Hz tone crosses zero upwards 440 times a second.
        var rising = 0;
        for (var i = 1; i < out.length; i++) {
          if (out[i - 1] < 0 && out[i] >= 0) rising++;
        }
        expect(rising, closeTo(440, 2), reason: '$rate');
      }
    });

    test('frequencies above 8 kHz are filtered instead of aliasing', () {
      final out = convert(
        pcmBytes(tone(500, rate: 48000, hz: 12000)),
        48000,
        1,
      );
      expect(rms(out), lessThan(200));
    });

    test('stereo is averaged into mono', () {
      final stereo = Int16List.fromList([1000, 3000, -500, -1500]);
      expect(convert(pcmBytes(stereo), 16000, 2), orderedEquals([2000, -1000]));
    });

    test('splitting the input anywhere does not change the output', () {
      final bytes = pcmBytes(tone(200, rate: 44100));
      final whole = convert(bytes, 44100, 1);
      // 333 is odd, so samples are split across chunks.
      expect(convert(bytes, 44100, 1, chunk: 333), orderedEquals(whole));
    });

    test('unsupported formats are detected', () {
      expect(PcmNormalizer.isSupported(16000, 1), isTrue);
      expect(PcmNormalizer.isSupported(4000, 1), isFalse);
      expect(PcmNormalizer.isSupported(48000, 6), isFalse);
    });
  });

  group('silence and noise detection', () {
    VoiceActivityEvent feed(
      VoiceActivityDetector detector,
      Int16List samples,
    ) => detector.add(samples);

    test('ends after the silence timeout but not on a pause between words', () {
      final detector = VoiceActivityDetector();
      expect(feed(detector, tone(300, amplitude: 0)), VoiceActivityEvent.none);
      expect(feed(detector, tone(500)), VoiceActivityEvent.none);
      expect(feed(detector, tone(1200, amplitude: 0)), VoiceActivityEvent.none);
      expect(feed(detector, tone(500)), VoiceActivityEvent.none);
      expect(feed(detector, tone(1700, amplitude: 0)), VoiceActivityEvent.none);
      expect(
        feed(detector, tone(200, amplitude: 0)),
        VoiceActivityEvent.endOfSpeech,
      );
    });

    test('the silence timeout is configurable', () {
      final detector = VoiceActivityDetector(
        const VoiceActivityConfig(silenceTimeout: Duration(milliseconds: 500)),
      );
      feed(detector, tone(400));
      expect(
        feed(detector, tone(520, amplitude: 0)),
        VoiceActivityEvent.endOfSpeech,
      );
    });

    test('reports no speech when nothing is said', () {
      final detector = VoiceActivityDetector();
      expect(feed(detector, tone(5900, amplitude: 0)), VoiceActivityEvent.none);
      expect(
        feed(detector, tone(200, amplitude: 0)),
        VoiceActivityEvent.noSpeech,
      );
      expect(detector.heardSpeech, isFalse);
    });

    test('flags loud steady background, quiet speech and clipping', () {
      final noisy = VoiceActivityDetector();
      feed(noisy, tone(2000, amplitude: 3000));
      expect(noisy.issues, contains(AudioIssue.backgroundNoise));

      final quiet = VoiceActivityDetector();
      feed(quiet, tone(500, amplitude: 0));
      feed(quiet, tone(1000, amplitude: 250));
      feed(quiet, tone(500, amplitude: 0));
      expect(quiet.issues, {AudioIssue.tooQuiet});

      final clipped = VoiceActivityDetector();
      feed(clipped, Int16List.fromList(List.filled(16000, 32767)));
      expect(clipped.issues, contains(AudioIssue.clipping));

      final clean = VoiceActivityDetector();
      feed(clean, tone(500, amplitude: 0));
      feed(clean, tone(1000));
      feed(clean, tone(500, amplitude: 0));
      expect(clean.issues, isEmpty);
    });
  });
}
