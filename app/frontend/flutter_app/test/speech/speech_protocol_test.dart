import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_app/src/features/speech/data/deepgram_transcriber.dart';
import 'package:flutter_app/src/features/speech/data/speech_token_client.dart';
import 'package:flutter_app/src/features/speech/data/stt_socket.dart';
import 'package:flutter_app/src/features/speech/data/stt_socket_io.dart';
import 'package:flutter_app/src/features/speech/domain/speech_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeSocket implements SttSocket {
  final incoming = StreamController<Object?>(sync: true);
  final sent = <Object>[];
  bool closed = false;

  @override
  Stream<Object?> get messages => incoming.stream;

  @override
  void add(Object data) => sent.add(data);

  @override
  Future<void> close() async => closed = true;

  void result(
    String text, {
    required bool isFinal,
    double confidence = 0.9,
    List<double>? wordConfidence,
  }) {
    final words = text.split(' ');
    incoming.add(
      jsonEncode({
        'type': 'Results',
        'is_final': isFinal,
        'channel': {
          'alternatives': [
            {
              'transcript': text,
              'confidence': confidence,
              'words': [
                for (var i = 0; i < words.length; i++)
                  {
                    'word': words[i].toLowerCase(),
                    'punctuated_word': words[i],
                    'start': i * 0.5,
                    'end': i * 0.5 + 0.4,
                    'confidence': wordConfidence?[i] ?? confidence,
                  },
              ],
            },
          ],
        },
      }),
    );
  }
}

void main() {
  test(
    'maps Deepgram websocket handshake failures without exposing details',
    () {
      expect(
        handshakeFailureCode(
          'Connection was not upgraded, HTTP status code: 401',
        ),
        SpeechFailureCode.credentialsRejected,
      );
      expect(
        handshakeFailureCode(
          'Connection was not upgraded, HTTP status code: 429',
        ),
        SpeechFailureCode.providerRateLimited,
      );
      expect(
        handshakeFailureCode(
          'Connection was not upgraded, HTTP status code: 400',
        ),
        SpeechFailureCode.providerInvalidResponse,
      );
      expect(
        handshakeFailureCode('unexpected websocket failure'),
        SpeechFailureCode.serviceUnavailable,
      );
    },
  );

  group('Deepgram protocol', () {
    late FakeSocket socket;
    late DeepgramTranscriber transcriber;
    late List<SttTranscript> updates;
    late List<Object> errors;

    setUp(() {
      socket = FakeSocket();
      transcriber = DeepgramTranscriber(socket);
      updates = [];
      errors = [];
      transcriber.updates.listen(updates.add, onError: errors.add);
    });

    test('partial results are replaced, final results accumulate with word confidence', () async {
      socket.result('I try', isFinal: false);
      await Future<void>.delayed(Duration.zero);
      expect(updates.last.interimText, 'I try');
      expect(updates.last.finalText, '');

      socket.result(
        'I try to learn.',
        isFinal: true,
        confidence: 0.9,
        wordConfidence: [0.99, 0.95, 0.9, 0.4],
      );
      socket.result('Every day.', isFinal: true, confidence: 0.6);
      await Future<void>.delayed(Duration.zero);
      expect(updates.last.finalText, 'I try to learn. Every day.');
      expect(updates.last.interimText, '');
      expect(updates.last.words.map((w) => w.text).take(2), ['I', 'try']);
      expect(
        updates.last.words.where((w) => w.isUncertain).map((w) => w.text),
        ['learn.'],
      );
      expect(updates.last.confidence, closeTo((0.9 * 4 + 0.6 * 2) / 6, 1e-9));
    });

    test(
      'audio is binary; finishing sends CloseStream and waits for the result',
      () async {
        transcriber.sendAudio(Uint8List.fromList([1, 0]));
        transcriber.sendAudio(Uint8List(0));
        transcriber.keepAlive();
        final done = transcriber.finish();
        transcriber.finish();
        expect(socket.sent, [
          [1, 0],
          '{"type":"KeepAlive"}',
          '{"type":"CloseStream"}',
        ]);
        socket.result('Hello.', isFinal: true);
        socket.incoming.add('{"type":"Metadata"}');
        expect((await done).finalText, 'Hello.');
        await transcriber.close();
        expect(socket.closed, isTrue);
      },
    );

    test('an unexpected close is a network failure', () async {
      await socket.incoming.close();
      await Future<void>.delayed(Duration.zero);
      expect((errors.single as SpeechFailure).code, SpeechFailureCode.network);
    });

    test('provider errors and garbage are reported', () async {
      socket.incoming.add('not json');
      await Future<void>.delayed(Duration.zero);
      expect(
        (errors.single as SpeechFailure).code,
        SpeechFailureCode.invalidResponse,
      );
    });

    test('provider error events expose only a safe failure category', () async {
      socket.incoming.add(
        jsonEncode({
          'type': 'Error',
          'description': 'Invalid authorization token',
          'message': 'sensitive provider detail',
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        (errors.single as SpeechFailure).code,
        SpeechFailureCode.credentialsRejected,
      );
    });

    test('closing while finishing without the last words fails instead of losing them', () async {
      socket.result('I try', isFinal: false);
      final expectation = expectLater(
        transcriber.finish(),
        throwsA(isA<SpeechFailure>()),
      );
      await socket.incoming.close();
      await expectation;
    });
  });

  group('token client', () {
    const url = 'wss://api.deepgram.com/v1/listen?model=nova-3';

    SpeechTokenClient client(
      Future<http.Response> Function(http.Request) handler, {
      Duration timeout = const Duration(seconds: 1),
    }) => SpeechTokenClient(
      baseUri: Uri.parse('https://api.example.test'),
      client: MockClient(handler),
      timeout: timeout,
    );

    Future<SpeechFailureCode> failureOf(SpeechTokenClient c) async {
      try {
        await c.fetch(accessToken: 'jwt', language: 'en-US');
      } on SpeechFailure catch (failure) {
        return failure.code;
      }
      fail('expected a failure');
    }

    http.Response grant(String websocketUrl) => http.Response(
      jsonEncode({
        'data': {
          'access_token': 'temp',
          'websocket_url': websocketUrl,
          'max_session_seconds': 30,
          'expires_in': 30,
        },
      }),
      200,
    );

    test('sends the session token and reads the grant', () async {
      late http.Request seen;
      final result = await client((request) async {
        seen = request;
        return grant(url);
      }).fetch(accessToken: 'jwt', language: 'en-GB');
      expect(seen.url.path, '/api/v1/speech/token');
      expect(seen.headers['authorization'], 'Bearer jwt');
      expect(seen.body, '{"language":"en-GB"}');
      expect(result.accessToken, 'temp');
      expect(result.websocketUrl.host, 'api.deepgram.com');
      expect(result.maxSession, const Duration(seconds: 30));
    });

    test('maps HTTP, network, timeout and invalid responses', () async {
      expect(
        await failureOf(client((_) async => http.Response('', 401))),
        SpeechFailureCode.unauthenticated,
      );
      expect(
        await failureOf(client((_) async => http.Response('', 429))),
        SpeechFailureCode.rateLimited,
      );
      expect(
        await failureOf(client((_) async => http.Response('', 503))),
        SpeechFailureCode.serviceUnavailable,
      );
      expect(
        await failureOf(
          client(
            (_) async => http.Response(
              jsonEncode({
                'error': {'code': 'STT_NOT_CONFIGURED'},
              }),
              503,
            ),
          ),
        ),
        SpeechFailureCode.notConfigured,
      );
      expect(
        await failureOf(
          client(
            (_) async => http.Response(
              jsonEncode({
                'error': {'code': 'STT_CREDENTIALS_REJECTED'},
              }),
              503,
            ),
          ),
        ),
        SpeechFailureCode.credentialsRejected,
      );
      expect(
        await failureOf(
          client(
            (_) async => http.Response(
              jsonEncode({
                'error': {'code': 'STT_UNAVAILABLE'},
                'details': {'reason': 'network'},
              }),
              503,
            ),
          ),
        ),
        SpeechFailureCode.providerNetwork,
      );
      expect(
        await failureOf(
          client(
            (_) async => http.Response(
              jsonEncode({
                'error': {'code': 'STT_UNAVAILABLE'},
                'details': {'reason': 'status_429'},
              }),
              503,
            ),
          ),
        ),
        SpeechFailureCode.providerRateLimited,
      );
      expect(
        await failureOf(
          client((_) async => throw http.ClientException('offline')),
        ),
        SpeechFailureCode.network,
      );
      expect(
        await failureOf(
          client(
            (_) => Completer<http.Response>().future,
            timeout: const Duration(milliseconds: 1),
          ),
        ),
        SpeechFailureCode.timeout,
      );
      expect(
        await failureOf(client((_) async => http.Response('oops', 200))),
        SpeechFailureCode.invalidResponse,
      );
      for (final bad in [
        'ws://api.deepgram.com/v1/listen',
        'wss://evil.example/v1/listen',
      ]) {
        expect(
          await failureOf(client((_) async => grant(bad))),
          SpeechFailureCode.invalidResponse,
        );
      }
    });
  });
}
