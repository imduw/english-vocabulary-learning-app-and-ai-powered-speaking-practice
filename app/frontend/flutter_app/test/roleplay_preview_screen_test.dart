import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/app/route_paths.dart';
import 'package:flutter_app/src/app/router.dart';
import 'package:flutter_app/src/features/ai/data/ai_api_client.dart';
import 'package:flutter_app/src/features/roleplay/application/roleplay_controller.dart';

class _ScenarioDraftController extends RoleplayController {
  @override
  RoleplayState build() => const RoleplayState(
    scenarioDescription: 'Check into a hotel after a late flight',
    scenarioLevel: 'A2',
    scenarioDraft: AiRoleplayScenario(
      title: 'Checking into a hotel',
      context: 'You arrive at a hotel after a late flight.',
      aiRole: 'a hotel receptionist',
      learnerRole: 'a guest',
      goal: 'Complete check-in and ask about breakfast.',
      talkingPoints: ['Reservation name', 'Breakfast time'],
      openingApproach: 'Ask for the reservation name.',
    ),
  );
}

void main() {
  testWidgets('generated role-play scenario can be reviewed before starting', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        roleplayControllerProvider.overrideWith(_ScenarioDraftController.new),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    router.go(AppRoutes.aiRoleplayPreview);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Checking into a hotel'), findsOneWidget);
    expect(find.text('a hotel receptionist'), findsOneWidget);
    expect(find.text('a guest'), findsOneWidget);
    expect(
      find.text('Complete check-in and ask about breakfast.'),
      findsOneWidget,
    );
    expect(find.text('A2 · Cơ bản'), findsOneWidget);
    expect(find.text('Tạo lại kịch bản'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
