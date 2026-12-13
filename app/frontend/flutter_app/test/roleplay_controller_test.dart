import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/data/sync/sync_api_client.dart';
import 'package:flutter_app/src/features/ai/application/ai_providers.dart';
import 'package:flutter_app/src/features/ai/data/ai_api_client.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/roleplay/application/roleplay_controller.dart';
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
  List<Map<String, dynamic>>? messages,
  String status = 'active',
  Map<String, dynamic>? report,
}) => {
  'session_id': _sessionId,
  'persona': 'barista',
  'level': 'A2',
  'status': status,
  'exchanges': messages == null ? 0 : (messages.length - 1) ~/ 2,
  'max_exchanges': 30,
  'updated_at': '2026-12-13T00:00:00.000Z',
  'messages':
      messages ??
      [
        {
          'role': 'assistant',
          'message': 'What would you like?',
          'correction': null,
          'suggest_end': false,
          'at': '2026-12-13T00:00:00.000Z',
        },
      ],
  'vocabulary': [],
  'report': report,
};

class _AuthenticatedController extends AuthController {
  @override
  AuthState build() => const AuthState(
    isAuthenticated: true,
    userId: _owner,
    userEmail: 'learner@example.com',
  );
}

void main() {
  test(
    'scenario generation can be reviewed and then used to start a session',
    () async {
      final requests = <http.Request>[];
      const scenario = AiRoleplayScenario(
        title: 'Checking into a hotel',
        context: 'You arrive at a hotel after a late flight.',
        aiRole: 'a hotel receptionist',
        learnerRole: 'a guest',
        goal: 'Complete check-in and ask about breakfast.',
        talkingPoints: ['Reservation name', 'Breakfast time'],
        openingApproach: 'Ask for the reservation name.',
      );
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') return _success({'items': []});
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
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedController.new),
          aiApiClientProvider.overrideWithValue(client),
        ],
      );
      final subscription = container.listen(
        roleplayControllerProvider,
        (_, _) {},
      );
      addTearDown(() {
        subscription.close();
        container.dispose();
        client.close();
      });

      final controller = container.read(roleplayControllerProvider.notifier);
      await controller.loadRecentSessions();
      await controller.generateScenario(
        description: 'Check in to a hotel after a late flight',
        level: 'A2',
      );
      expect(
        container.read(roleplayControllerProvider).scenarioDraft?.title,
        scenario.title,
      );

      await controller.start();
      final state = container.read(roleplayControllerProvider);
      expect(state.session?.scenario?.aiRole, scenario.aiRole);
      expect(state.scenarioDraft, isNull);
      expect(jsonDecode(requests.last.body), {
        'description': 'Check in to a hotel after a late flight',
        'scenario': scenario.toJson(),
        'level': 'A2',
      });
    },
  );

  test('scenario generation clears its spinner when AI client initialization fails', () async {
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_AuthenticatedController.new),
        aiApiClientProvider.overrideWith((_) {
          throw StateError('AI client initialization failed');
        }),
      ],
    );
    final subscription = container.listen(
      roleplayControllerProvider,
      (_, _) {},
    );
    addTearDown(() {
      subscription.close();
      container.dispose();
    });

    await container
        .read(roleplayControllerProvider.notifier)
        .generateScenario(description: 'Order coffee');

    final state = container.read(roleplayControllerProvider);
    expect(state.isGeneratingScenario, isFalse);
    expect(state.errorMessage, contains('lỗi kết nối'));
  });

  test(
    'deleting a recent session removes it only after API confirmation',
    () async {
      final requests = <http.Request>[];
      final client = AiApiClient(
        baseUri: Uri.parse('https://api.lexi.test'),
        session: () async =>
            AccessSession(owner: _owner, accessToken: 'access-token'),
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return _success({
              'items': [
                {
                  'session_id': _sessionId,
                  'persona': 'Checking into a hotel',
                  'level': 'A2',
                  'status': 'completed',
                  'exchanges': 3,
                  'updated_at': '2026-12-13T00:00:00.000Z',
                },
              ],
              'pagination': {'limit': 10, 'offset': 0, 'has_more': false},
            });
          }
          return _success({'deleted': true});
        }),
      );
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedController.new),
          aiApiClientProvider.overrideWithValue(client),
        ],
      );
      final subscription = container.listen(
        roleplayControllerProvider,
        (_, _) {},
      );
      addTearDown(() {
        subscription.close();
        container.dispose();
        client.close();
      });

      final controller = container.read(roleplayControllerProvider.notifier);
      await controller.loadRecentSessions();
      expect(
        container.read(roleplayControllerProvider).recentSessions,
        hasLength(1),
      );

      await controller.deleteRecentSession(_sessionId);

      expect(requests.last.method, 'DELETE');
      expect(
        requests.last.url.path,
        '/api/v1/ai/roleplay/sessions/$_sessionId',
      );
      expect(
        container.read(roleplayControllerProvider).recentSessions,
        isEmpty,
      );
      expect(
        container.read(roleplayControllerProvider).deletingSessionId,
        isNull,
      );
    },
  );

  test('session history failure does not block personas or starting a new roleplay', () async {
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
        if (request.method == 'GET' && request.url.path.endsWith('/sessions')) {
          return http.Response(
            jsonEncode({
              'status': 'error',
              'data': null,
              'error': {'code': 'NOT_FOUND', 'message': 'Not found'},
              'metadata': {},
            }),
            404,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return _success(_session());
      }),
    );
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_AuthenticatedController.new),
        aiApiClientProvider.overrideWithValue(client),
      ],
    );
    final subscription = container.listen(
      roleplayControllerProvider,
      (_, _) {},
    );
    addTearDown(() {
      subscription.close();
      container.dispose();
      client.close();
    });

    final controller = container.read(roleplayControllerProvider.notifier);
    await controller.loadRecentSessions();

    var state = container.read(roleplayControllerProvider);
    expect(state.isLoading, isFalse);
    expect(
      state.recentSessionsError,
      contains('Bạn vẫn có thể tạo tình huống'),
    );

    await controller.start(persona: 'barista', level: 'A2');
    state = container.read(roleplayControllerProvider);
    expect(state.session?.persona, 'barista');
    expect(requests.last.method, 'POST');
  });

  test(
    'roleplay controller retries the same message id after lost response',
    () async {
      final requests = <http.Request>[];
      var droppedResponse = false;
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
          if (request.url.path.endsWith('/sessions') &&
              request.method == 'GET') {
            return _success({'items': []});
          }

          if (request.url.path.endsWith('/sessions') &&
              request.method == 'POST') {
            return _success(_session());
          }
          if (request.url.path.endsWith('/messages')) {
            if (!droppedResponse) {
              droppedResponse = true;
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'status': 'error',
                    'data': null,
                    'error': {
                      'code': 'SERVICE_UNAVAILABLE',
                      'message': 'Provider is temporarily unavailable',
                    },
                    'metadata': {},
                  }),
                ),
                503,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            return _success(
              _session(
                messages: [
                  {
                    'role': 'assistant',
                    'message': 'What would you like?',
                    'correction': null,
                    'suggest_end': false,
                    'at': '2026-12-13T00:00:00.000Z',
                  },
                  {
                    'role': 'user',
                    'message': body['message'],
                    'client_message_id': body['client_message_id'],
                    'at': '2026-12-13T00:00:01.000Z',
                  },
                  {
                    'role': 'assistant',
                    'message': 'Would you like it hot or iced?',
                    'correction': null,
                    'suggest_end': false,
                    'at': '2026-12-13T00:00:02.000Z',
                  },
                ],
              ),
            );
          }
          return _success(
            _session(
              status: 'completed',
              report: {'encouragement': 'Làm tốt lắm.'},
            ),
          );
        }),
      );
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedController.new),
          aiApiClientProvider.overrideWithValue(client),
        ],
      );
      final subscription = container.listen(
        roleplayControllerProvider,
        (_, _) {},
      );
      addTearDown(() {
        subscription.close();
        container.dispose();
        client.close();
      });

      final controller = container.read(roleplayControllerProvider.notifier);
      await controller.loadRecentSessions();
      await controller.start(persona: 'barista', level: 'A2');
      await controller.sendMessage('A latte, please.');

      var state = container.read(roleplayControllerProvider);
      expect(state.errorMessage, contains('tạm thời không khả dụng'));
      expect(state.retryMessage, 'A latte, please.');
      expect(state.retryMessageId, isNotNull);
      expect(state.session!.messages, hasLength(2));
      final firstBody = jsonDecode(requests[2].body) as Map<String, dynamic>;
      final firstMessageId = firstBody['client_message_id'];

      await controller.retryMessage();
      state = container.read(roleplayControllerProvider);
      expect(state.errorMessage, isNull);
      expect(state.retryMessageId, isNull);
      expect(state.session!.messages, hasLength(3));
      final retryBody = jsonDecode(requests[3].body) as Map<String, dynamic>;
      expect(retryBody['client_message_id'], firstMessageId);
      expect(firstMessageId, isNotEmpty);

      await controller.end();
      state = container.read(roleplayControllerProvider);
      expect(state.session!.isCompleted, isTrue);
      expect(state.session!.report?['encouragement'], 'Làm tốt lắm.');
    },
  );
}
