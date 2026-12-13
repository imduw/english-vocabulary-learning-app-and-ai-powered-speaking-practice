import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/features/ai/data/ai_api_client.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/roleplay/application/roleplay_controller.dart';
import 'package:flutter_app/src/features/roleplay/presentation/roleplay_screen.dart';

const _owner = '00000000-0000-4000-8000-000000000099';
const _sessionId = '00000000-0000-4000-8000-000000000101';

class _RecentSessionController extends RoleplayController {
  int deleteCount = 0;

  @override
  RoleplayState build() => const RoleplayState(
    recentSessions: [
      AiRoleplaySessionSummary(
        id: _sessionId,
        persona: 'Checking into a hotel',
        level: 'A2',
        status: 'completed',
        exchanges: 2,
        updatedAt: '2026-12-13T00:00:00.000Z',
      ),
    ],
  );

  @override
  Future<void> loadRecentSessions() async {}

  @override
  Future<void> deleteRecentSession(String sessionId) async {
    deleteCount++;
    state = state.copyWith(
      recentSessions: state.recentSessions
          .where((session) => session.id != sessionId)
          .toList(),
    );
  }
}

class _AuthenticatedController extends AuthController {
  @override
  AuthState build() => const AuthState(
    isAuthenticated: true,
    userId: _owner,
    userEmail: 'learner@example.com',
  );
}

void main() {
  testWidgets('owner confirms deletion before recent session is removed', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_AuthenticatedController.new),
        roleplayControllerProvider.overrideWith(_RecentSessionController.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AiRoleplayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final state = container.read(roleplayControllerProvider);
    expect(state.recentSessions, hasLength(1));
    final controller = container.read(
      roleplayControllerProvider.notifier,
    ) as _RecentSessionController;
    expect(controller.deleteCount, 0);
    expect(find.text('Checking into a hotel'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text(
        'Toàn bộ nội dung và nhận xét của phiên sẽ bị xóa vĩnh viễn. Bạn không thể hoàn tác thao tác này.',
      ),
      findsOneWidget,
    );
    expect(controller.deleteCount, 0);

    await tester.tap(find.text('Xóa'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Checking into a hotel'), findsNothing);
    expect(controller.deleteCount, 1);
    expect(tester.takeException(), isNull);
  });
}
