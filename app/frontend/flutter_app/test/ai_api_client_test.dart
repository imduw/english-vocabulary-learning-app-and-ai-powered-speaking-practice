import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/data/sync/sync_api_client.dart';
import 'package:flutter_app/src/features/ai/data/ai_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _owner = '00000000-0000-4000-8000-000000000099';
const _sessionId = '00000000-0000-4000-8000-000000000101';

http.Response _success(Object data) => http.Response.bytes(
  utf8.encode(
    jsonEncode({'status': 'ok', 'data': data, 'error': null, 'metadata': {}}),
  ),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _session({
  String status = 'active',
  Map<String, dynamic>? report,
}) => {
  'session_id': '00000000-0000-4000-8000-000000000101',
  'persona': 'barista',
  'level': 'A2',
  'status': status,
  'exchanges': 1,
  'max_exchanges': 30,
  'updated_at': '2026-12-13T00:00:00.000Z',
  'messages': [
    {
      'role': 'assistant',
      'message': 'What would you like?',
      'correction': null,
      'suggest_end': false,
      'at': '2026-12-13T00:00:00.000Z',
    },
  ],
  'vocabulary': [
    {
      'card_id': '00000000-0000-4000-8000-000000000102',
      'word': 'latte',
      'used_count': 0,
      'first_used_turn': null,
    },
  ],
  'report': report,
};

void main() {
  test(
    'generates, previews, and creates a custom role-play scenario',
    () async {
      final requests = <http.Request>[];
      const scenario = AiRoleplayScenario(
        title: 'Checking into a hotel',
        context: 'You arrive at a hotel after a late flight.',
        aiRole: 'a hotel receptionist',
        learnerRole: 'a guest',
        goal: 'Complete check-in and ask about breakfast.',
        talkingPoints: ['Reservation name', 'Breakfast time'],
        openingApproach: 'Greet the guest and ask for the reservation name.',
      );
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/scenarios')) {
            return _success(scenario.toJson());
          }
          return _success({
            ..._session(),
            'persona': scenario.title,
            'scenario': scenario.toJson(),
          });
        }),
      );
      addTearDown(client.close);

      final generated = await client.generateRoleplayScenario(
        description: 'Check in to a hotel after a late flight',
        level: 'A2',
      );
      final session = await client.createRoleplay(
        description: 'Check in to a hotel after a late flight',
        scenario: generated,
        level: 'A2',
      );

      expect(generated.title, scenario.title);
      expect(session.scenario?.aiRole, scenario.aiRole);
      expect(requests[0].url.path, '/api/v1/ai/roleplay/scenarios');
      expect(jsonDecode(requests[0].body), {
        'description': 'Check in to a hotel after a late flight',
        'level': 'A2',
      });
      expect(requests[1].url.path, '/api/v1/ai/roleplay/sessions');
      expect(jsonDecode(requests[1].body), {
        'description': 'Check in to a hotel after a late flight',
        'scenario': scenario.toJson(),
        'level': 'A2',
      });
    },
  );

  test(
    'explanation and example requests use the documented AI contract',
    () async {
      final requests = <http.Request>[];
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/explanations')) {
            return _success({
              'word': 'curious',
              'level': 'A2',
              'source': 'ai',
              'entries': [
                {
                  'part_of_speech': 'adjective',
                  'definition': 'Wanting to know more.',
                  'translation': 'tò mò',
                  'pronunciation': {'ipa': '/ˈkjʊəriəs/'},
                  'cefr_level': 'A2',
                  'etymology': null,
                  'collocations': ['curious about'],
                  'mnemonic': null,
                  'nuance': null,
                },
              ],
            });
          }
          return _success({
            'word': 'curious',
            'level': null,
            'examples': [
              {
                'segments': [
                  {'text': 'I am ', 'highlight': false},
                  {'text': 'curious', 'highlight': true},
                  {'text': ' about the project.', 'highlight': false},
                ],
                'translation': 'Tôi tò mò về dự án.',
                'grammar_point': null,
              },
              {
                'segments': [
                  {'text': 'She is ', 'highlight': false},
                  {'text': 'curious', 'highlight': true},
                ],
                'translation': 'Cô ấy tò mò.',
                'grammar_point': null,
              },
              {
                'segments': [
                  {'text': 'Stay ', 'highlight': false},
                  {'text': 'curious', 'highlight': true},
                ],
                'translation': 'Hãy luôn ham học hỏi.',
                'grammar_point': null,
              },
            ],
          });
        }),
      );

      final explanation = await client.explain(word: ' curious ', level: 'A2');
      final examples = await client.examples(
        word: 'curious',
        meaning: 'tò mò',
        tone: 'neutral',
      );

      expect(requests[0].url.path, '/api/v1/ai/vocabulary/explanations');
      expect(requests[0].headers['authorization'], 'Bearer access-token');
      expect(jsonDecode(requests[0].body), {
        'word': 'curious',
        'level': 'A2',
        'language': 'vi',
      });
      expect(explanation.entries.single.translation, 'tò mò');
      expect(explanation.entries.single.ipa, '/ˈkjʊəriəs/');
      expect(requests[1].url.path, '/api/v1/ai/vocabulary/examples');
      expect(jsonDecode(requests[1].body), {
        'word': 'curious',
        'meaning': 'tò mò',
        'tone': 'neutral',
      });
      expect(examples, hasLength(3));
      expect(examples.first.sentence, 'I am curious about the project.');
    },
  );

  test(
    'deletes a roleplay session with an authenticated DELETE request',
    () async {
      final requests = <http.Request>[];
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((request) async {
          requests.add(request);
          return _success({'deleted': true});
        }),
      );
      addTearDown(client.close);

      await client.deleteRoleplay(_sessionId);

      expect(requests.single.method, 'DELETE');
      expect(
        requests.single.url.path,
        '/api/v1/ai/roleplay/sessions/$_sessionId',
      );
      expect(requests.single.body, isEmpty);
    },
  );

  test('roleplay session messages reuse client id and parse report', () async {
    final requests = <http.Request>[];
    final client = AiApiClient(
      baseUri: Uri.parse('https://api.lexi.test'),
      session: () async =>
          AccessSession(owner: _owner, accessToken: 'access-token'),
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/personas')) {
          return _success([
            {
              'id': 'barista',
              'title': 'Barista',
              'situation': 'Ordering at a café.',
              'learner_role': 'a customer',
            },
          ]);
        }
        if (request.url.path.endsWith('/sessions') && request.method == 'GET') {
          return _success({
            'items': [
              {
                'session_id': '00000000-0000-4000-8000-000000000101',
                'persona': 'barista',
                'level': 'A2',
                'status': 'active',
                'exchanges': 1,
                'updated_at': '2026-12-13T00:00:00.000Z',
              },
            ],
            'pagination': {'limit': 10, 'offset': 0, 'has_more': false},
          });
        }
        if (request.url.path.endsWith('/sessions') &&
            request.method == 'POST') {
          return _success(_session());
        }
        if (request.url.path.endsWith('/messages')) {
          return _success(_session());
        }
        return _success(
          _session(
            status: 'completed',
            report: {
              'grammar': {'rating': 'good', 'comment': 'Rõ ràng.'},
              'pronunciation': {'assessed': false, 'reason': 'Text only.'},
            },
          ),
        );
      }),
    );

    final personas = await client.personas();
    final recentSessions = await client.listRoleplays();
    final session = await client.createRoleplay(
      persona: 'barista',
      level: 'A2',
    );
    final reply = await client.sendRoleplayMessage(
      sessionId: session.id,
      message: 'A latte, please.',
      clientMessageId: '00000000-0000-4000-8000-000000000103',
    );
    final ended = await client.endRoleplay(session.id);

    expect(personas.single.id, 'barista');
    expect(recentSessions.single.id, session.id);
    expect(recentSessions.single.exchanges, 1);
    expect(requests[1].url.path, '/api/v1/ai/roleplay/sessions');
    expect(requests[1].url.queryParameters, {'limit': '10', 'offset': '0'});
    expect(requests[2].url.path, '/api/v1/ai/roleplay/sessions');
    expect(jsonDecode(requests[2].body), {'persona': 'barista', 'level': 'A2'});
    expect(
      requests[3].url.path,
      '/api/v1/ai/roleplay/sessions/${session.id}/messages',
    );
    expect(jsonDecode(requests[3].body), {
      'message': 'A latte, please.',
      'client_message_id': '00000000-0000-4000-8000-000000000103',
    });
    expect(reply.vocabulary.single.word, 'latte');
    expect(
      requests[4].url.path,
      '/api/v1/ai/roleplay/sessions/${session.id}/end',
    );
    expect(ended.isCompleted, isTrue);
    expect(ended.report?['grammar'], isA<Map>());
  });

  test(
    'requires an authenticated session and maps retryable provider errors',
    () async {
      var sent = false;
      final guestClient = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async => null,
        client: MockClient((_) async {
          sent = true;
          return _success({});
        }),
      );
      await expectLater(
        guestClient.personas(),
        throwsA(
          isA<AiApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(sent, isFalse);

      final limitedClient = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'status': 'error',
              'data': null,
              'error': {'code': 'AI_PROVIDER_BUSY', 'message': 'Do not expose'},
              'metadata': {},
            }),
            429,
            headers: {'retry-after': '2'},
          ),
        ),
      );
      await expectLater(
        limitedClient.explain(word: 'test'),
        throwsA(
          isA<AiApiException>()
              .having((error) => error.statusCode, 'statusCode', 429)
              .having((error) => error.retryAfter?.inSeconds, 'retryAfter', 2)
              .having(
                (error) => error.message,
                'message',
                isNot(contains('Do not expose')),
              ),
        ),
      );
    },
  );

  test('distinguishes backend and provider AI rate limits', () async {
    const messages = {
      'AI_REQUEST_IN_PROGRESS':
          'Yêu cầu AI trước vẫn đang xử lý. Chờ phản hồi rồi gửi tiếp.',
      'AI_RATE_LIMITED':
          'Đã chạm giới hạn yêu cầu AI trong phút này. Vui lòng đợi rồi thử lại.',
      'AI_DAILY_QUOTA_EXCEEDED':
          'Đã chạm hạn mức AI trong ngày của tài khoản. Vui lòng thử lại sau khi hạn mức được làm mới.',
      'AI_PROVIDER_BUSY':
          'Gemini đang giới hạn yêu cầu hoặc quota. Hãy kiểm tra hạn mức Gemini và thử lại sau.',
    };

    for (final entry in messages.entries) {
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'status': 'error',
              'data': null,
              'error': {'code': entry.key, 'message': 'private upstream detail'},
              'metadata': {},
            }),
            429,
          ),
        ),
      );
      await expectLater(
        client.explain(word: 'test'),
        throwsA(
          isA<AiApiException>()
              .having((error) => error.code, 'code', entry.key)
              .having((error) => error.message, 'message', entry.value),
        ),
      );
    }
  });

  test(
    'rejects unsafe API origins and malformed successful envelopes',
    () async {
      expect(
        () => AiApiClient(
          baseUri: Uri.parse('http://api.lexi.test'),
          session: () async => null,
        ),
        throwsArgumentError,
      );
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((_) async => _success({'items': 'invalid'})),
      );
      await expectLater(client.personas(), throwsFormatException);
    },
  );

  test('allows private LAN HTTP only when explicitly enabled for development', () async {
    expect(
      () => AiApiClient(
        baseUri: Uri.parse('http://192.168.110.131:3001'),
        session: () async => null,
      ),
      throwsArgumentError,
    );
    expect(
      () => AiApiClient(
        baseUri: Uri.parse('http://8.8.8.8:3001'),
        allowDevelopmentHttp: true,
        session: () async => null,
      ),
      throwsArgumentError,
    );

    final client = AiApiClient(
      baseUri: Uri.parse('http://192.168.110.131:3001'),
      allowDevelopmentHttp: true,
      session: () async =>
          AccessSession(owner: _owner, accessToken: 'access-token'),
      client: MockClient((request) async {
        expect(request.url.origin, 'http://192.168.110.131:3001');
        return _success({'items': []});
      }),
    );
    addTearDown(client.close);

    expect(await client.personas(), isEmpty);
  });

  test('explains when the connected backend has no roleplay routes', () async {
    final client = AiApiClient(
      baseUri: Uri.parse('https://api.lexi.test'),
      session: () async =>
          AccessSession(owner: _owner, accessToken: 'access-token'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'error',
            'data': null,
            'error': {'code': 'NOT_FOUND', 'message': 'Request rejected'},
            'metadata': {},
          }),
          404,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    await expectLater(
      client.personas(),
      throwsA(
        isA<AiApiException>().having(
          (error) => error.message,
          'message',
          contains('Backend chưa có API tình huống Role-play'),
        ),
      ),
    );
  });

  test('explains when the backend has no configured AI provider', () async {
    final client = AiApiClient(
      baseUri: Uri.parse('https://api.lexi.test'),
      session: () async =>
          AccessSession(owner: _owner, accessToken: 'access-token'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'error',
            'data': null,
            'error': {'code': 'AI_UNAVAILABLE', 'message': 'Unavailable'},
            'metadata': {},
          }),
          503,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    await expectLater(
      client.personas(),
      throwsA(
        isA<AiApiException>().having(
          (error) => error.message,
          'message',
          contains('GEMINI_API_KEY'),
        ),
      ),
    );
  });
}
