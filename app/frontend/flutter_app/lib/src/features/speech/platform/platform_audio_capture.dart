import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../domain/speech_models.dart';
import 'audio_capture.dart';

/// Bridge to `AudioCapturePlugin.kt`.
class PlatformAudioCapture implements AudioCapture {
  static const _methods = MethodChannel('lexi/audio_capture');
  static const _events = EventChannel('lexi/audio_capture/events');

  @override
  Stream<CaptureEvent> get events =>
      _events.receiveBroadcastStream().map((Object? event) {
        if (event is Uint8List) return CaptureData(event);
        if (event == 'interrupted') return const CaptureInterrupted();
        return const CaptureError();
      });

  @override
  Future<CaptureFormat> start() async {
    try {
      final format = await _methods.invokeMapMethod<String, int>('start');
      return CaptureFormat(
        sampleRate: format!['sampleRate']!,
        channels: format['channels']!,
      );
    } on MissingPluginException {
      throw const SpeechFailure(SpeechFailureCode.unsupported);
    } on PlatformException {
      throw const SpeechFailure(SpeechFailureCode.recorderUnavailable);
    }
  }

  @override
  Future<void> pause() => _invoke('pause');

  @override
  Future<void> resume() => _invoke('resume');

  @override
  Future<void> stop() => _invoke('stop');

  Future<void> _invoke(String method) async {
    try {
      await _methods.invokeMethod<void>(method);
    } on MissingPluginException {
      throw const SpeechFailure(SpeechFailureCode.unsupported);
    } on PlatformException {
      throw const SpeechFailure(SpeechFailureCode.recorderUnavailable);
    }
  }
}

class DeviceMicrophonePermission implements MicrophonePermission {
  @override
  Future<MicrophonePermissionStatus> request() async {
    final status = await Permission.microphone.request();
    if (status.isGranted || status.isLimited) {
      return MicrophonePermissionStatus.granted;
    }
    return status.isPermanentlyDenied || status.isRestricted
        ? MicrophonePermissionStatus.permanentlyDenied
        : MicrophonePermissionStatus.denied;
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}
