import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../local/app_database.dart';
import '../sync/retry_policy.dart';
import '../sync/sync_api_client.dart';

class ProgressApiClient {
  ProgressApiClient({
    required this.baseUri,
    required String owner,
    required this.session,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    bool allowDevelopmentHttp = false,
  }) : owner = checkedId(owner),
       _client = client ?? http.Client(),
       _ownsClient = client == null {
    final local = [
      'localhost',
      '127.0.0.1',
      '::1',
      '[::1]',
      '10.0.2.2',
    ].contains(baseUri.host);
    if (baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        !['', '/'].contains(baseUri.path) ||
        (baseUri.scheme != 'https' &&
            !(allowDevelopmentHttp && local && baseUri.scheme == 'http'))) {
      throw ArgumentError('Trusted HTTPS API origin required');
    }
  }

  final Uri baseUri;
  final String owner;
  final Future<AccessSession?> Function() session;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;
  bool _closed = false;

  Future<Json> submitReview(Json event) async {
    final data = await _request('POST', '/api/v1/progress/review', body: event);
    final receipt = Json.from(data['event'] as Map);
    final state = Json.from(data['state'] as Map);
    if (receipt['id'] != event['id'] ||
        receipt['card_id'] != event['card_id'] ||
        receipt['quality'] != event['quality'] ||
        receipt['reviewed_at'] != event['reviewed_at'] ||
        receipt['timezone_at_review'] != event['timezone_at_review'] ||
        receipt['algorithm_version'] != 'sm2-v1' ||
        state['card_id'] != event['card_id'] ||
        state['algorithm_version'] != 'sm2-v1' ||
        state['repetitions'] is! int ||
        state['interval_days'] is! int ||
        state['ease_factor'] is! num ||
        state['total_reviews'] is! int ||
        state['last_reviewed_at'] is! String ||
        state['due_at'] is! String) {
      throw const FormatException('Invalid progress review receipt');
    }
    return state;
  }

  Future<Json> getSummary() async {
    final data = await _request('GET', '/api/v1/progress/summary');
    for (final field in [
      'total_cards',
      'new_count',
      'relearning_count',
      'learning_count',
      'mastered_count',
      'due_today_count',
      'current_streak',
      'total_reviews',
    ]) {
      if (data[field] is! int || (data[field] as int) < 0) {
        throw FormatException('Invalid progress summary field: $field');
      }
    }
    if (data['timezone'] is! String ||
        data['today'] is! String ||
        data['activity'] is! List) {
      throw const FormatException('Invalid progress summary');
    }
    return data;
  }

  Future<List<Json>> getHistory({int limit = 5, int offset = 0}) async {
    if (limit < 1 || limit > 100 || offset < 0) {
      throw ArgumentError('Invalid progress history query');
    }
    final data = await _request(
      'GET',
      Uri(
        path: '/api/v1/progress/history',
        queryParameters: {'limit': '$limit', 'offset': '$offset'},
      ).toString(),
    );
    final values = data['items'];
    if (values is! List) {
      throw const FormatException('Invalid progress history response');
    }
    return values.map((value) {
      final event = Json.from(value as Map);
      if (event['id'] is! String ||
          event['card_id'] is! String ||
          event['quality'] is! int ||
          event['reviewed_at'] is! String ||
          event['timezone_at_review'] is! String ||
          event['algorithm_version'] != 'sm2-v1') {
        throw const FormatException('Invalid progress history event');
      }
      return event;
    }).toList();
  }

  Future<Json> getChanges(String? cursor, {int limit = 100}) async {
    if (limit < 1 || limit > 100) {
      throw ArgumentError('Invalid progress changes limit');
    }
    final data = await _request(
      'GET',
      Uri(
        path: '/api/v1/progress/changes',
        queryParameters: {'limit': '$limit', 'cursor': ?cursor},
      ).toString(),
    );
    final values = data['events'];
    final nextCursor = data['next_cursor'];
    if (values is! List || data['has_more'] is! bool || nextCursor is! String) {
      throw const FormatException('Invalid progress changes response');
    }
    final events = values.map((value) {
      final event = Json.from(value as Map);
      if (event['user_id'] != owner ||
          event['sequence'] is! String ||
          event['id'] is! String ||
          event['card_id'] is! String ||
          event['quality'] is! int ||
          event['reviewed_at'] is! String ||
          event['received_at'] is! String ||
          event['timezone_at_review'] is! String ||
          event['algorithm_version'] != 'sm2-v1') {
        throw const FormatException('Invalid or foreign progress change');
      }
      return event;
    }).toList();
    return {
      'events': events,
      'has_more': data['has_more'],
      'next_cursor': nextCursor,
    };
  }

  Future<Json> _request(String method, String path, {Json? body}) async {
    if (_closed) throw SyncFailure('stopped');
    AccessSession? credentials;
    try {
      credentials = await session().timeout(timeout);
    } catch (_) {
      throw SyncFailure('auth_required', status: 401);
    }
    if (_closed ||
        credentials == null ||
        credentials.owner.toLowerCase() != owner ||
        credentials.accessToken.isEmpty) {
      throw SyncFailure('auth_required', status: 401);
    }
    final abort = Completer<void>();
    final timer = Timer(timeout, () {
      if (!abort.isCompleted) abort.complete();
    });
    final request =
        http.AbortableRequest(
            method,
            baseUri.resolve(path),
            abortTrigger: abort.future,
          )
          ..headers.addAll({
            'authorization': 'Bearer ${credentials.accessToken}',
            'accept': 'application/json',
            if (body != null) 'content-type': 'application/json',
          });
    if (body != null) request.body = jsonEncode(body);
    try {
      final response = await _client.send(request).timeout(timeout);
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(timeout)) {
        if (bytes.length + chunk.length > 2 * 1024 * 1024) {
          throw const FormatException('Progress response too large');
        }
        bytes.addAll(chunk);
      }
      final root = Json.from(jsonDecode(utf8.decode(bytes)) as Map);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = root['error'];
        throw SyncFailure(
          error is Map && error['code'] is String
              ? error['code'] as String
              : 'http_error',
          status: response.statusCode,
          retryAfter: RetryPolicy.parseRetryAfter(
            response.headers['retry-after'],
            DateTime.now(),
          ),
        );
      }
      if (root['status'] != 'ok' || root['error'] != null) {
        throw const FormatException('Invalid progress response envelope');
      }
      final rawData = root['data'];
      if (method == 'GET' && path.startsWith('/api/v1/progress/history')) {
        if (rawData is! List) {
          throw const FormatException('Invalid progress history data');
        }
        return {'items': rawData};
      }
      if (rawData is! Map) {
        throw const FormatException('Invalid progress response data');
      }
      return Json.from(rawData);
    } on SyncFailure {
      rethrow;
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Invalid progress response shape');
    } on TimeoutException {
      throw SyncFailure('network');
    } catch (_) {
      throw SyncFailure('network');
    } finally {
      timer.cancel();
      if (!abort.isCompleted) abort.complete();
    }
  }

  void close() {
    _closed = true;
    if (_ownsClient) _client.close();
  }
}
