/// Minimal text/binary socket so the protocol can be tested without a network.
abstract interface class SttSocket {
  Stream<Object?> get messages;
  void add(Object data);
  Future<void> close();
}

typedef SttSocketConnector = Future<SttSocket> Function(
  Uri uri,
  Map<String, String> headers,
);
