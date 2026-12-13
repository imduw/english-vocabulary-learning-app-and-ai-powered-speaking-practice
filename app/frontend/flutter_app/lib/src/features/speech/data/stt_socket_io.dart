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
  } on WebSocketException {
    throw const SpeechFailure(SpeechFailureCode.serviceUnavailable);
  } on IOException {
    throw const SpeechFailure(SpeechFailureCode.network);
  }
}
