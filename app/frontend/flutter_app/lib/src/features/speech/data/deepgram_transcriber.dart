import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../domain/speech_models.dart';
import 'live_transcriber.dart';
import 'stt_socket.dart';

/// Deepgram `/v1/listen` streaming protocol.
class DeepgramTranscriber implements LiveTranscriber {
  DeepgramTranscriber(this._socket) {
    _subscription = _socket.messages.listen(
      _onMessage,
      onError: (Object _) => _fail(SpeechFailureCode.network),
      onDone: _onDone,
    );
  }

  final SttSocket _socket;
  late final StreamSubscription<Object?> _subscription;
  final _updates = StreamController<SttTranscript>.broadcast();
  final _done = Completer<SttTranscript>();

  final List<String> _segments = [];
  final List<SttWord> _words = [];
  double _confidenceSum = 0;
  int _confidenceWeight = 0;
  SttTranscript _current = const SttTranscript();
  bool _finishing = false;
  bool _gotMetadata = false;
  bool _closed = false;

  @override
  Stream<SttTranscript> get updates => _updates.stream;

  @override
  void sendAudio(Uint8List pcm) {
    // An empty binary frame would be read as a close request by the provider.
    if (!_closed && !_done.isCompleted && pcm.isNotEmpty) _socket.add(pcm);
  }

  @override
  void keepAlive() => _send('KeepAlive');

  @override
  Future<SttTranscript> finish() {
    if (!_finishing) {
      _finishing = true;
      _send('CloseStream');
    }
    return _done.future;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription.cancel();
    // Nobody may be waiting for the result of an abandoned session.
    if (!_done.isCompleted) _done.complete(_current);
    unawaited(_updates.close());
    try {
      await _socket.close();
    } catch (_) {
      // The connection is being discarded anyway.
    }
  }

  void _send(String type) {
    if (!_closed && !_done.isCompleted) _socket.add(jsonEncode({'type': type}));
  }

  void _onMessage(Object? message) {
    if (_closed || message is! String) return;
    try {
      final json = jsonDecode(message) as Map<String, dynamic>;
      switch (json['type']) {
        case 'Results':
          _onResults(json);
        case 'Metadata':
          // Sent after the last result once CloseStream has been processed.
          if (_finishing) {
            _gotMetadata = true;
            _complete();
          }
        case 'Error':
          _fail(_providerErrorCode(json));
      }
    } on FormatException {
      _fail(SpeechFailureCode.invalidResponse);
    } on TypeError {
      _fail(SpeechFailureCode.invalidResponse);
    }
  }

  SpeechFailureCode _providerErrorCode(Map<String, dynamic> json) {
    final details = [
      json['code'],
      json['description'],
      json['message'],
    ].whereType<String>().join(' ').toLowerCase();
    if (details.contains('auth') ||
        details.contains('token') ||
        details.contains('credential')) {
      return SpeechFailureCode.credentialsRejected;
    }
    if (details.contains('rate') || details.contains('limit')) {
      return SpeechFailureCode.providerRateLimited;
    }
    if (details.contains('model') ||
        details.contains('language') ||
        details.contains('encoding') ||
        details.contains('sample_rate') ||
        details.contains('invalid')) {
      return SpeechFailureCode.providerInvalidResponse;
    }
    return SpeechFailureCode.providerUnavailable;
  }

  void _onResults(Map<String, dynamic> json) {
    final channel = json['channel'] as Map<String, dynamic>;
    final best =
        (channel['alternatives'] as List).first as Map<String, dynamic>;
    final text = (best['transcript'] as String).trim();
    final words = [
      for (final item in (best['words'] as List? ?? const []))
        _word(item as Map<String, dynamic>),
    ];
    final isFinal = json['is_final'] == true;
    if (isFinal && text.isNotEmpty) {
      _segments.add(text);
      _words.addAll(words);
      final confidence = best['confidence'];
      if (confidence is num && words.isNotEmpty) {
        _confidenceSum += confidence * words.length;
        _confidenceWeight += words.length;
      }
    }
    _current = SttTranscript(
      finalText: _segments.join(' '),
      interimText: isFinal ? '' : text,
      words: List.unmodifiable(_words),
      interimWords: isFinal ? const [] : words,
      confidence: _confidenceWeight == 0
          ? null
          : _confidenceSum / _confidenceWeight,
    );
    _updates.add(_current);
  }

  static SttWord _word(Map<String, dynamic> json) => SttWord(
    text: (json['punctuated_word'] ?? json['word']) as String,
    start: _seconds(json['start'] as num),
    end: _seconds(json['end'] as num),
    confidence: (json['confidence'] as num?)?.toDouble(),
  );

  static Duration _seconds(num value) =>
      Duration(microseconds: (value * 1000000).round());

  void _onDone() {
    if (_closed || _done.isCompleted) return;
    if (_finishing) {
      // A clean close without any answer to CloseStream means lost audio.
      if (_gotMetadata || _current.interimText.isEmpty) {
        _complete();
      } else {
        _fail(SpeechFailureCode.network);
      }
    } else {
      _fail(SpeechFailureCode.network);
    }
  }

  void _complete() {
    if (!_done.isCompleted) _done.complete(_current);
  }

  void _fail(SpeechFailureCode code) {
    if (_closed || _done.isCompleted) return;
    final failure = SpeechFailure(code);
    if (_finishing) {
      _done.completeError(failure);
    } else {
      _done.complete(_current);
      _updates.addError(failure);
    }
  }
}
