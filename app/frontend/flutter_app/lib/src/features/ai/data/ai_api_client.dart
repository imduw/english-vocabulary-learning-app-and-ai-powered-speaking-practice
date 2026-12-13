import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../data/local/app_database.dart';
import '../../../data/sync/retry_policy.dart';
import '../../../data/sync/sync_api_client.dart';
import '../../auth/data/auth_api_client.dart';

bool _isPrivateIpv4(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return false;
  final octets = parts.map(int.tryParse).toList(growable: false);
  if (octets.any((octet) => octet == null || octet < 0 || octet > 255)) {
    return false;
  }
  final first = octets[0]!;
  final second = octets[1]!;
  return first == 10 ||
      (first == 172 && second >= 16 && second <= 31) ||
      (first == 192 && second == 168);
}

class AiApiException implements Exception {
  const AiApiException(
    this.message, {
    this.code,
    this.statusCode,
    this.retryAfter,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final Duration? retryAfter;

  @override
  String toString() => message;
}

class AiExplanationEntry {
  const AiExplanationEntry({
    this.partOfSpeech,
    this.definition,
    this.translation,
    this.ipa,
    this.cefrLevel,
    this.etymology,
    this.collocations = const [],
    this.mnemonic,
    this.nuance,
  });

  final String? partOfSpeech;
  final String? definition;
  final String? translation;
  final String? ipa;
  final String? cefrLevel;
  final String? etymology;
  final List<String> collocations;
  final String? mnemonic;
  final String? nuance;
}

class AiExplanation {
  const AiExplanation({
    required this.word,
    required this.source,
    required this.entries,
    this.level,
  });

  final String word;
  final String? level;
  final String source;
  final List<AiExplanationEntry> entries;
}

class AiExampleSegment {
  const AiExampleSegment({required this.text, required this.highlight});

  final String text;
  final bool highlight;
}

class AiExample {
  const AiExample({
    required this.segments,
    required this.translation,
    this.grammarPoint,
  });

  final List<AiExampleSegment> segments;
  final String translation;
  final String? grammarPoint;

  String get sentence => segments.map((segment) => segment.text).join();
}

class AiPersona {
  const AiPersona({
    required this.id,
    required this.title,
    required this.situation,
    required this.learnerRole,
  });

  final String id;
  final String title;
  final String situation;
  final String learnerRole;
}

class AiRoleplayCorrection {
  const AiRoleplayCorrection({
    required this.category,
    required this.original,
    required this.suggestion,
    required this.explanation,
  });

  final String category;
  final String original;
  final String suggestion;
  final String explanation;
}

class AiRoleplayMessage {
  const AiRoleplayMessage({
    required this.role,
    required this.message,
    this.correction,
    this.suggestEnd = false,
  });

  final String role;
  final String message;
  final AiRoleplayCorrection? correction;
  final bool suggestEnd;
}

class AiRoleplayWord {
  const AiRoleplayWord({
    required this.word,
    required this.usedCount,
    this.firstUsedTurn,
  });

  final String word;
  final int usedCount;
  final int? firstUsedTurn;
}

class AiRoleplayScenario {
  const AiRoleplayScenario({
    required this.title,
    required this.context,
    required this.aiRole,
    required this.learnerRole,
    required this.goal,
    required this.talkingPoints,
    required this.openingApproach,
  });

  final String title;
  final String context;
  final String aiRole;
  final String learnerRole;
  final String goal;
  final List<String> talkingPoints;
  final String openingApproach;

  Json toJson() => {
    'title': title,
    'context': context,
    'ai_role': aiRole,
    'learner_role': learnerRole,
    'goal': goal,
    'talking_points': talkingPoints,
    'opening_approach': openingApproach,
  };
}

class AiRoleplaySessionSummary {
  const AiRoleplaySessionSummary({
    required this.id,
    required this.persona,
    required this.status,
    required this.exchanges,
    required this.updatedAt,
    this.level,
    this.scenario,
  });

  final String id;
  final String persona;
  final String status;
  final int exchanges;
  final String updatedAt;
  final String? level;
  final AiRoleplayScenario? scenario;
}

class AiRoleplaySession {
  const AiRoleplaySession({
    required this.id,
    required this.persona,
    required this.status,
    required this.messages,
    required this.vocabulary,
    required this.exchanges,
    required this.maxExchanges,
    required this.updatedAt,
    this.level,
    this.report,
    this.scenario,
  });

  final String id;
  final String persona;
  final String status;
  final List<AiRoleplayMessage> messages;
  final List<AiRoleplayWord> vocabulary;
  final int exchanges;
  final int maxExchanges;
  final String updatedAt;
  final String? level;
  final Json? report;
  final AiRoleplayScenario? scenario;

  bool get isCompleted => status != 'active';
}

class AiApiClient {
  AiApiClient({
    required this.baseUri,
    required this.session,
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
    bool allowDevelopmentHttp = false,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null {
    final local = {
      'localhost',
      '127.0.0.1',
      '::1',
      '[::1]',
      '10.0.2.2',
    }.contains(baseUri.host);
    final privateLan = allowDevelopmentHttp && _isPrivateIpv4(baseUri.host);
    if (baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        !['', '/'].contains(baseUri.path) ||
        (baseUri.scheme != 'https' &&
            !(allowDevelopmentHttp &&
                (local || privateLan) &&
                baseUri.scheme == 'http'))) {
      throw ArgumentError('Trusted HTTPS API origin required');
    }
  }

  final Uri baseUri;
  final Future<AccessSession?> Function() session;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;
  bool _closed = false;

  Future<AiExplanation> explain({
    required String word,
    String? level,
    String language = 'vi',
  }) async {
    final body = <String, dynamic>{'word': word.trim(), 'language': language};
    if (level != null) body['level'] = level;
    final data = await _request(
      'POST',
      '/api/v1/ai/vocabulary/explanations',
      body: body,
    );
    return AiExplanation(
      word: _string(data, 'word'),
      level: _nullableString(data, 'level'),
      source: _string(data, 'source'),
      entries: _list(data, 'entries', (entry) {
        final pronunciation = entry['pronunciation'];
        return AiExplanationEntry(
          partOfSpeech: _nullableString(entry, 'part_of_speech'),
          definition: _nullableString(entry, 'definition'),
          translation: _nullableString(entry, 'translation'),
          ipa: pronunciation is Map
              ? _nullableString(Json.from(pronunciation), 'ipa')
              : null,
          cefrLevel: _nullableString(entry, 'cefr_level'),
          etymology: _nullableString(entry, 'etymology'),
          collocations: _stringList(entry, 'collocations'),
          mnemonic: _nullableString(entry, 'mnemonic'),
          nuance: _nullableString(entry, 'nuance'),
        );
      }),
    );
  }

  Future<List<AiExample>> examples({
    required String word,
    String? level,
    String? meaning,
    String? topic,
    String tone = 'neutral',
  }) async {
    final body = <String, dynamic>{'word': word.trim(), 'tone': tone};
    if (level != null) body['level'] = level;
    if (meaning?.trim().isNotEmpty == true) {
      body['meaning'] = meaning!.trim();
    }
    if (topic?.trim().isNotEmpty == true) body['topic'] = topic!.trim();
    final data = await _request(
      'POST',
      '/api/v1/ai/vocabulary/examples',
      body: body,
    );
    return _list(data, 'examples', (example) {
      final segments = _list(example, 'segments', (segment) {
        final highlighted = segment['highlight'];
        if (highlighted is! bool) {
          throw const FormatException('Invalid AI example highlight');
        }
        return AiExampleSegment(
          text: _string(segment, 'text'),
          highlight: highlighted,
        );
      });
      return AiExample(
        segments: segments,
        translation: _string(example, 'translation'),
        grammarPoint: _nullableString(example, 'grammar_point'),
      );
    });
  }

  Future<List<AiPersona>> personas() async {
    final data = await _request('GET', '/api/v1/ai/roleplay/personas');
    final raw = data['items'];
    if (raw is! List) throw const FormatException('Invalid AI personas');
    return raw.map((item) {
      final persona = Json.from(item as Map);
      return AiPersona(
        id: _string(persona, 'id'),
        title: _string(persona, 'title'),
        situation: _string(persona, 'situation'),
        learnerRole: _string(persona, 'learner_role'),
      );
    }).toList();
  }

  Future<AiRoleplayScenario> generateRoleplayScenario({
    required String description,
    String? level,
  }) async {
    final body = <String, dynamic>{'description': description.trim()};
    if (level != null) body['level'] = level;
    final data = await _request(
      'POST',
      '/api/v1/ai/roleplay/scenarios',
      body: body,
    );
    return _parseRoleplayScenario(data);
  }

  Future<AiRoleplaySession> createRoleplay({
    String? persona,
    String? description,
    AiRoleplayScenario? scenario,
    String? level,
    String? deckId,
    List<String>? cardIds,
  }) async {
    final body = <String, dynamic>{};
    if (scenario != null && description?.trim().isNotEmpty == true) {
      body
        ..['description'] = description!.trim()
        ..['scenario'] = scenario.toJson();
    } else if (persona != null) {
      body['persona'] = persona;
    } else {
      throw ArgumentError('Provide a generated scenario or a legacy persona');
    }
    if (level != null) body['level'] = level;
    if (deckId != null) body['deck_id'] = deckId;
    if (cardIds != null) body['card_ids'] = cardIds;
    final data = await _request(
      'POST',
      '/api/v1/ai/roleplay/sessions',
      body: body,
    );
    return _parseRoleplaySession(data);
  }

  Future<AiRoleplaySession> getRoleplay(String sessionId) async {
    final data = await _request(
      'GET',
      '/api/v1/ai/roleplay/sessions/$sessionId',
    );
    return _parseRoleplaySession(data);
  }

  Future<void> deleteRoleplay(String sessionId) async {
    final data = await _request(
      'DELETE',
      '/api/v1/ai/roleplay/sessions/$sessionId',
    );
    if (data['deleted'] != true) {
      throw const FormatException('Invalid AI role-play deletion response');
    }
  }

  Future<List<AiRoleplaySessionSummary>> listRoleplays({
    int limit = 10,
    int offset = 0,
  }) async {
    final data = await _request(
      'GET',
      Uri(
        path: '/api/v1/ai/roleplay/sessions',
        queryParameters: {'limit': '$limit', 'offset': '$offset'},
      ).toString(),
    );
    return _list(data, 'items', (item) {
      final rawScenario = item['scenario'];
      if (rawScenario != null && rawScenario is! Map) {
        throw const FormatException('Invalid AI role-play scenario');
      }
      return AiRoleplaySessionSummary(
        id: _string(item, 'session_id'),
        persona: _string(item, 'persona'),
        scenario: rawScenario is Map
            ? _parseRoleplayScenario(Json.from(rawScenario))
            : null,
        level: _nullableString(item, 'level'),
        status: _string(item, 'status'),
        exchanges: _integer(item, 'exchanges'),
        updatedAt: _string(item, 'updated_at'),
      );
    });
  }

  Future<AiRoleplaySession> sendRoleplayMessage({
    required String sessionId,
    required String message,
    required String clientMessageId,
  }) async {
    final data = await _request(
      'POST',
      '/api/v1/ai/roleplay/sessions/$sessionId/messages',
      body: {'message': message.trim(), 'client_message_id': clientMessageId},
    );
    return _parseRoleplaySession(data);
  }

  Future<AiRoleplaySession> endRoleplay(String sessionId) async {
    final data = await _request(
      'POST',
      '/api/v1/ai/roleplay/sessions/$sessionId/end',
      body: const {},
    );
    return _parseRoleplaySession(data);
  }

  Future<Json> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (_closed) {
      throw const AiApiException('Yêu cầu AI đã dừng.', code: 'stopped');
    }
    late final AccessSession? credentials;
    try {
      credentials = await session().timeout(timeout);
    } on TimeoutException {
      throw const AiApiException('Phiên đăng nhập đã hết thời gian.');
    } on AuthApiException catch (error) {
      throw AiApiException(
        error.message,
        code: 'auth_required',
        statusCode: error.statusCode ?? 401,
      );
    } on FormatException {
      rethrow;
    }
    if (credentials == null ||
        credentials.owner.isEmpty ||
        credentials.accessToken.isEmpty) {
      throw const AiApiException(
        'Đăng nhập để sử dụng tính năng AI.',
        code: 'auth_required',
        statusCode: 401,
      );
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
            'Accept': 'application/json',
            'Authorization': 'Bearer ${credentials.accessToken}',
            if (body != null) 'Content-Type': 'application/json',
          });
    if (body != null) request.body = jsonEncode(body);
    try {
      final response = await _client.send(request).timeout(timeout);
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(timeout)) {
        if (bytes.length + chunk.length > 1024 * 1024) {
          throw const FormatException('AI response too large');
        }
        bytes.addAll(chunk);
      }
      final root = Json.from(jsonDecode(utf8.decode(bytes)) as Map);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = root['error'];
        final code = error is Map && error['code'] is String
            ? error['code'] as String
            : 'AI_REQUEST_FAILED';
        throw AiApiException(
          _errorMessage(response.statusCode, code, path),
          code: code,
          statusCode: response.statusCode,
          retryAfter: RetryPolicy.parseRetryAfter(
            response.headers['retry-after'],
            DateTime.now(),
          ),
        );
      }
      if (root['status'] != 'ok' || root['error'] != null) {
        throw const FormatException('Invalid AI response envelope');
      }
      final value = root['data'];
      if (value is Map) return Json.from(value);
      if (value is List) return {'items': value};
      throw const FormatException('Invalid AI response data');
    } on AiApiException {
      rethrow;
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Invalid AI response shape');
    } on TimeoutException {
      throw const AiApiException(
        'AI đang phản hồi chậm. Hãy thử lại.',
        code: 'timeout',
      );
    } on http.ClientException {
      throw const AiApiException(
        'Không thể kết nối dịch vụ AI. Kiểm tra mạng rồi thử lại.',
        code: 'network',
      );
    } finally {
      timer.cancel();
      if (!abort.isCompleted) abort.complete();
    }
  }

  AiRoleplaySession _parseRoleplaySession(Json data) {
    final rawMessages = data['messages'];
    final rawWords = data['vocabulary'];
    final rawScenario = data['scenario'];
    if (rawMessages is! List ||
        rawWords is! List ||
        (rawScenario != null && rawScenario is! Map)) {
      throw const FormatException('Invalid AI role-play session');
    }
    return AiRoleplaySession(
      id: _string(data, 'session_id'),
      persona: _string(data, 'persona'),
      level: _nullableString(data, 'level'),
      status: _string(data, 'status'),
      exchanges: _integer(data, 'exchanges'),
      maxExchanges: _integer(data, 'max_exchanges'),
      updatedAt: _string(data, 'updated_at'),
      messages: rawMessages.map((value) {
        final message = Json.from(value as Map);
        final correction = message['correction'];
        final parsedCorrection = correction is Map
            ? _parseCorrection(Json.from(correction))
            : null;
        return AiRoleplayMessage(
          role: _string(message, 'role'),
          message: _string(message, 'message'),
          correction: parsedCorrection,
          suggestEnd: message['suggest_end'] == true,
        );
      }).toList(),
      vocabulary: rawWords.map((value) {
        final word = Json.from(value as Map);
        return AiRoleplayWord(
          word: _string(word, 'word'),
          usedCount: _integer(word, 'used_count'),
          firstUsedTurn: word['first_used_turn'] as int?,
        );
      }).toList(),
      report: data['report'] is Map ? Json.from(data['report'] as Map) : null,
      scenario: rawScenario is Map
          ? _parseRoleplayScenario(Json.from(rawScenario))
          : null,
    );
  }

  AiRoleplayScenario _parseRoleplayScenario(Json data) => AiRoleplayScenario(
    title: _string(data, 'title'),
    context: _string(data, 'context'),
    aiRole: _string(data, 'ai_role'),
    learnerRole: _string(data, 'learner_role'),
    goal: _string(data, 'goal'),
    talkingPoints: _stringList(data, 'talking_points'),
    openingApproach: _string(data, 'opening_approach'),
  );

  AiRoleplayCorrection _parseCorrection(Json data) => AiRoleplayCorrection(
    category: _string(data, 'category'),
    original: _string(data, 'original'),
    suggestion: _string(data, 'suggestion'),
    explanation: _string(data, 'explanation'),
  );

  static List<T> _list<T>(Json data, String key, T Function(Json) parse) {
    final value = data[key];
    if (value is! List) throw FormatException('Invalid AI $key');
    return value.map((item) => parse(Json.from(item as Map))).toList();
  }

  static List<String> _stringList(Json data, String key) {
    final value = data[key];
    if (value is! List || value.any((item) => item is! String)) {
      throw FormatException('Invalid AI $key');
    }
    return value.cast<String>();
  }

  static String _string(Json data, String key) {
    final value = data[key];
    if (value is! String) throw FormatException('Invalid AI $key');
    return value;
  }

  static String? _nullableString(Json data, String key) {
    final value = data[key];
    if (value != null && value is! String) {
      throw FormatException('Invalid AI $key');
    }
    return value as String?;
  }

  static int _integer(Json data, String key) {
    final value = data[key];
    if (value is! int) throw FormatException('Invalid AI $key');
    return value;
  }

  static String _errorMessage(int status, String code, String path) =>
      switch ((status, path)) {
        (404, '/api/v1/ai/roleplay/personas') => 'Backend chưa có API tình huống Role-play. Hãy cập nhật hoặc khởi động lại backend.',
        (404, '/api/v1/ai/roleplay/scenarios') => 'Backend chưa có API tạo kịch bản Role-play. Hãy cập nhật backend và chạy migration mới.',
        (404, '/api/v1/ai/roleplay/sessions') => 'Backend chưa có API phiên Role-play mới. Hãy cập nhật backend và chạy migration mới.',
        _ when status == 429 && code == 'AI_REQUEST_IN_PROGRESS' =>
          'Yêu cầu AI trước vẫn đang xử lý. Chờ phản hồi rồi gửi tiếp.',
        _ when status == 429 && code == 'AI_RATE_LIMITED' =>
          'Đã chạm giới hạn yêu cầu AI trong phút này. Vui lòng đợi rồi thử lại.',
        _ when status == 429 && code == 'AI_DAILY_QUOTA_EXCEEDED' =>
          'Đã chạm hạn mức AI trong ngày của tài khoản. Vui lòng thử lại sau khi hạn mức được làm mới.',
        _ when status == 429 && code == 'AI_PROVIDER_BUSY' =>
          'Gemini đang giới hạn yêu cầu hoặc quota. Hãy kiểm tra hạn mức Gemini và thử lại sau.',
        _ when status >= 500 && code == 'AI_UNAVAILABLE' =>
          'AI chưa sẵn sàng. Hãy kiểm tra GEMINI_API_KEY và log backend.',
        _ => switch (status) {
          401 => 'Đăng nhập lại để tiếp tục sử dụng AI.',
          404 => 'Không tìm thấy hội thoại hoặc dữ liệu học tập.',
          409 => 'Phiên hội thoại đã thay đổi hoặc kết thúc. Hãy tải lại.',
          410 => 'Phiên hội thoại đã hết hạn. Hãy bắt đầu phiên mới.',
          422 => 'Nội dung chưa thể xử lý. Hãy thử cách diễn đạt khác.',
          429 => 'Dịch vụ AI đang giới hạn yêu cầu. Vui lòng đợi rồi thử lại.',
          >= 500 => 'Dịch vụ AI tạm thời không khả dụng. Hãy thử lại sau.',
          _ => 'Yêu cầu AI không thành công ($code).',
        },
      };

  void close() {
    _closed = true;
    if (_ownsClient) _client.close();
  }
}
