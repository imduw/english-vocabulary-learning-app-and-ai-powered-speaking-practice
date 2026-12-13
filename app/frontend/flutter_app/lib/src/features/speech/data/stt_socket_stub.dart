import '../domain/speech_models.dart';
import 'stt_socket.dart';

/// Web build: audio capture is Android-only for now.
Future<SttSocket> connectSttSocket(
  Uri uri,
  Map<String, String> headers,
) async => throw const SpeechFailure(SpeechFailureCode.unsupported);
