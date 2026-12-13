import 'dart:math' as math;
import 'dart:typed_data';

/// Turns little-endian 16-bit PCM at the device's rate and channel count into
/// the 16 kHz mono stream sent to the recognizer. Works chunk by chunk: the
/// result does not depend on where the input is split.
class PcmNormalizer {
  PcmNormalizer({required this.sampleRate, required this.channels})
    : _step = sampleRate / outputRate,
      // Low-pass below the lower Nyquist frequency to avoid aliasing.
      _cutoff = sampleRate > outputRate ? 0.95 * outputRate / sampleRate : 1.0 {
    _halfWidth = sampleRate == outputRate ? 0 : (16 / _cutoff).ceil();
  }

  static const int outputRate = 16000;

  final int sampleRate;
  final int channels;
  final double _step;
  final double _cutoff;
  late final int _halfWidth;

  final List<int> _pendingBytes = [];
  final List<double> _buffer = [];
  int _bufferStart = 0;
  int _inputCount = 0;
  int _outputCount = 0;

  static bool isSupported(int sampleRate, int channels) =>
      sampleRate >= 8000 &&
      sampleRate <= 192000 &&
      (channels == 1 || channels == 2);

  Int16List add(Uint8List bytes) {
    _pendingBytes.addAll(bytes);
    final frameBytes = 2 * channels;
    final frames = _pendingBytes.length ~/ frameBytes;
    final data = ByteData.sublistView(
      Uint8List.fromList(_pendingBytes.sublist(0, frames * frameBytes)),
    );
    _pendingBytes.removeRange(0, frames * frameBytes);
    final mono = List<double>.generate(frames, (i) {
      var sum = 0;
      for (var c = 0; c < channels; c++) {
        sum += data.getInt16(i * frameBytes + 2 * c, Endian.little);
      }
      return sum / channels;
    });
    _inputCount += frames;
    if (sampleRate == outputRate) return _toInt16(mono);
    _buffer.addAll(mono);
    return _resample(flush: false);
  }

  /// Emits the samples still held back by the filter. Call once, at the end.
  Int16List flush() =>
      sampleRate == outputRate ? Int16List(0) : _resample(flush: true);

  Int16List _resample({required bool flush}) {
    final out = <double>[];
    final total = (_inputCount / _step).floor();
    while (_outputCount < total) {
      final position = _outputCount * _step;
      final last = (position + _halfWidth).floor();
      if (!flush && last >= _inputCount) break;
      var sum = 0.0;
      var weights = 0.0;
      for (var n = (position - _halfWidth).ceil(); n <= last; n++) {
        if (n < 0 || n >= _inputCount) continue;
        final distance = position - n;
        final x = math.pi * _cutoff * distance;
        final sinc = x == 0 ? 1.0 : math.sin(x) / x;
        final window =
            0.5 + 0.5 * math.cos(math.pi * distance / (_halfWidth + 1));
        sum += _buffer[n - _bufferStart] * sinc * window;
        weights += sinc * window;
      }
      out.add(weights == 0 ? 0 : sum / weights);
      _outputCount++;
    }
    final keepFrom = math.max(0, (_outputCount * _step - _halfWidth).floor());
    if (keepFrom > _bufferStart) {
      _buffer.removeRange(0, math.min(_buffer.length, keepFrom - _bufferStart));
      _bufferStart = keepFrom;
    }
    return _toInt16(out);
  }

  static Int16List _toInt16(List<double> samples) => Int16List.fromList([
    for (final s in samples) s.round().clamp(-32768, 32767),
  ]);

  static Uint8List toBytes(Int16List samples) {
    final bytes = ByteData(samples.length * 2);
    for (var i = 0; i < samples.length; i++) {
      bytes.setInt16(i * 2, samples[i], Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}
