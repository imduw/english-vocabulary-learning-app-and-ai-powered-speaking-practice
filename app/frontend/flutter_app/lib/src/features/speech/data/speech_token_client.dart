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
        if (response.statusCode == 503) {
          switch (_errorCode(response.body)) {
            case 'STT_NOT_CONFIGURED':
              throw const SpeechFailure(SpeechFailureCode.notConfigured);
            case 'STT_CREDENTIALS_REJECTED':
              throw const SpeechFailure(SpeechFailureCode.credentialsRejected);
            case 'STT_UNAVAILABLE':
              throw SpeechFailure(
                _providerFailure(_errorReason(response.body)),
              );
          }
        }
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

  String? _errorCode(String body) {
    try {
      final root = jsonDecode(body) as Map<String, dynamic>;
      final error = root['error'];
      return error is Map<String, dynamic> && error['code'] is String
          ? error['code'] as String
          : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  String? _errorReason(String body) {
    try {
      final root = jsonDecode(body) as Map<String, dynamic>;
      final details = root['details'];
      return details is Map<String, dynamic> && details['reason'] is String
          ? details['reason'] as String
          : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  SpeechFailureCode _providerFailure(String? reason) => switch (reason) {
    'network' => SpeechFailureCode.providerNetwork,
    'status_429' => SpeechFailureCode.providerRateLimited,
    'invalid_response' => SpeechFailureCode.providerInvalidResponse,
    'status_400' || 'status_404' => SpeechFailureCode.providerInvalidResponse,
    'status_500' ||
    'status_502' ||
    'status_503' ||
    'status_504' => SpeechFailureCode.providerUnavailable,
    _ => SpeechFailureCode.serviceUnavailable,
  };
}
