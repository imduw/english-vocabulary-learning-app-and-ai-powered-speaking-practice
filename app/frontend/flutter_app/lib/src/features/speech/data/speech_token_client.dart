import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/speech_models.dart';

class SpeechGrant {
  const SpeechGrant({
    required this.accessToken,
    required this.websocketUrl,
    required this.maxSession,
  });

  final String accessToken;
  final Uri websocketUrl;
  final Duration maxSession;
}

/// Asks our backend for a short-lived provider token. The app never holds the
/// provider API key.
class SpeechTokenClient {
  SpeechTokenClient({
    required this.baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final Uri baseUri;
  final Duration timeout;
  final http.Client _client;

  Future<SpeechGrant> fetch({
    required String accessToken,
    required String language,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            baseUri.resolve('/api/v1/speech/token'),
            headers: {
              'authorization': 'Bearer $accessToken',
              'content-type': 'application/json',
            },
            body: jsonEncode({'language': language}),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const SpeechFailure(SpeechFailureCode.timeout);
    } catch (_) {
      throw const SpeechFailure(SpeechFailureCode.network);
    }
    switch (response.statusCode) {
      case 200:
        break;
      case 401:
        throw const SpeechFailure(SpeechFailureCode.unauthenticated);
      case 429:
        throw const SpeechFailure(SpeechFailureCode.rateLimited);
      default:
        throw const SpeechFailure(SpeechFailureCode.serviceUnavailable);
    }
    try {
      final data =
          (jsonDecode(response.body) as Map<String, dynamic>)['data']
              as Map<String, dynamic>;
      final url = Uri.parse(data['websocket_url'] as String);
      // Audio and token only ever go to the expected provider, over TLS.
      if (url.scheme != 'wss' || url.host != 'api.deepgram.com') {
        throw const FormatException('unexpected speech endpoint');
      }
      return SpeechGrant(
        accessToken: data['access_token'] as String,
        websocketUrl: url,
        maxSession: Duration(seconds: data['max_session_seconds'] as int),
      );
    } on FormatException {
      throw const SpeechFailure(SpeechFailureCode.invalidResponse);
    } on TypeError {
      throw const SpeechFailure(SpeechFailureCode.invalidResponse);
    }
  }
}
