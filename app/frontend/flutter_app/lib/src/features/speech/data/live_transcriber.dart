import 'dart:typed_data';

import '../domain/speech_models.dart';

/// One streaming recognition session. Implementations are single-use.
abstract interface class LiveTranscriber {
  /// Emits growing transcripts; errors are [SpeechFailure]s.
  Stream<SttTranscript> get updates;

  /// 16 kHz mono signed 16-bit little-endian PCM.
  void sendAudio(Uint8List pcm);

  /// Keeps the connection open while no audio is sent (paused).
  void keepAlive();

  /// No more audio: resolves with the final transcript.
  Future<SttTranscript> finish();

  Future<void> close();
}
