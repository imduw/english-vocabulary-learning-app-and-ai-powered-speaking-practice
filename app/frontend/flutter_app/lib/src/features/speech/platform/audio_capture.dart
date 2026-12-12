import 'dart:typed_data';

/// Format the device actually delivers; it may differ from the 16 kHz request.
class CaptureFormat {
  const CaptureFormat({required this.sampleRate, required this.channels});

  final int sampleRate;
  final int channels;
}

sealed class CaptureEvent {
  const CaptureEvent();
}

/// Little-endian signed 16-bit PCM, interleaved.
class CaptureData extends CaptureEvent {
  const CaptureData(this.bytes);
  final Uint8List bytes;
}

/// Another app took the audio focus, e.g. an incoming call.
class CaptureInterrupted extends CaptureEvent {
  const CaptureInterrupted();
}

class CaptureError extends CaptureEvent {
  const CaptureError();
}

/// Microphone access. Methods throw a SpeechFailure when the device refuses.
abstract interface class AudioCapture {
  Stream<CaptureEvent> get events;
  Future<CaptureFormat> start();
  Future<void> pause();
  Future<void> resume();

  /// Releases the microphone. Safe to call when not recording.
  Future<void> stop();
}

enum MicrophonePermissionStatus { granted, denied, permanentlyDenied }

abstract interface class MicrophonePermission {
  Future<MicrophonePermissionStatus> request();
  Future<void> openSettings();
}
