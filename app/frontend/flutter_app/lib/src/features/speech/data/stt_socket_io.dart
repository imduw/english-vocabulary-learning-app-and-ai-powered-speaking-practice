import 'dart:io';

import '../domain/speech_models.dart';
import 'stt_socket.dart';

class _IoSttSocket implements SttSocket {
  _IoSttSocket(this._socket);

  final WebSocket _socket;

  @override
  Stream<Object?> get messages => _socket;

  @override
  void add(Object data) => _socket.add(data);

  @override
  Future<void> close() async {
    await _socket.close();
  }
}

Future<SttSocket> connectSttSocket(Uri uri, Map<String, String> headers) async {
  try {
    final socket = await WebSocket.connect(uri.toString(), headers: headers);
    socket.pingInterval = const Duration(seconds: 5);
    return _IoSttSocket(socket);
  } on WebSocketException catch (error) {
    throw SpeechFailure(_handshakeFailureCode(error.message));
  } on IOException {
    throw const SpeechFailure(SpeechFailureCode.network);
  }
}

SpeechFailureCode handshakeFailureCode(String message) =>
    _handshakeFailureCode(message);

SpeechFailureCode _handshakeFailureCode(String message) {
  final status = RegExp(
    r'HTTP status code:\s*(\d{3})',
    caseSensitive: false,
  ).firstMatch(message)?.group(1);
  return switch (status) {
    '401' || '403' => SpeechFailureCode.credentialsRejected,
    '429' => SpeechFailureCode.providerRateLimited,
    '400' || '404' => SpeechFailureCode.providerInvalidResponse,
    '500' || '502' || '503' || '504' => SpeechFailureCode.providerUnavailable,
    _ => SpeechFailureCode.serviceUnavailable,
  };
}
