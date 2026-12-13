import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/src/app/route_paths.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/roleplay/application/roleplay_controller.dart';
import 'package:flutter_app/src/features/roleplay/presentation/roleplay_screen.dart';

class _UnauthenticatedController extends AuthController {
  @override
  AuthState build() => const AuthState(hasSeenOnboarding: true);
}

class _EmptyRoleplayController extends RoleplayController {
  @override
  RoleplayState build() => const RoleplayState();
}

Widget _page(String label) => Scaffold(body: Center(child: Text(label)));

GoRouter _router({String initialLocation = AppRoutes.home, Object? extra}) =>
    GoRouter(
      initialLocation: initialLocation,
      initialExtra: extra,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) => navigationShell,
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  builder: (_, _) => _page('Home screen'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.vocabulary,
                  builder: (_, _) => _page('Vocabulary screen'),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.learningPlan,
          builder: (_, _) => _page('Learning plan screen'),
        ),
        GoRoute(
          path: AppRoutes.aiRoleplay,
          builder: (_, state) => AiRoleplayScreen(
            fallbackLocation: state.extra is String
                ? state.extra! as String
                : AppRoutes.home,
          ),
        ),
        GoRoute(
          path: AppRoutes.aiRoleplayPreview,
          builder: (_, _) => _page('Preview screen'),
        ),
        GoRoute(
          path: AppRoutes.aiRoleplayResult,
          builder: (_, _) => _page('Result screen'),
        ),
      ],
    );

Future<void> _pump(WidgetTester tester, GoRouter router) async {
  final container = ProviderContainer(
    overrides: [
      authControllerProvider.overrideWith(_UnauthenticatedController.new),
      roleplayControllerProvider.overrideWith(_EmptyRoleplayController.new),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Back from Role-play returns to Home when opened from Home', (
    tester,
  ) async {
    final router = _router();
    await _pump(tester, router);

    router.push(AppRoutes.aiRoleplay, extra: AppRoutes.home);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Home screen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Back from Role-play returns to Learning Plan when opened from that screen',
    (tester) async {
      final router = _router();
      await _pump(tester, router);

      router.push(AppRoutes.learningPlan);
      await tester.pumpAndSettle();
      router.push(AppRoutes.aiRoleplay, extra: AppRoutes.learningPlan);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Learning plan screen'), findsOneWidget);
      expect(find.text('Home screen'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Android system Back returns to the originating screen', (
    tester,
  ) async {
    final router = _router();
    await _pump(tester, router);

    router.push(AppRoutes.learningPlan);
    await tester.pumpAndSettle();
    router.push(AppRoutes.aiRoleplay, extra: AppRoutes.learningPlan);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Learning plan screen'), findsOneWidget);
    expect(find.text('Home screen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a direct Role-play link uses its originating fallback location',
    (tester) async {
      final router = _router(
        initialLocation: AppRoutes.aiRoleplay,
        extra: AppRoutes.learningPlan,
      );
      await _pump(tester, router);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Learning plan screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('back unwinds result then Role-play to the original screen', (
    tester,
  ) async {
    final router = _router();
    await _pump(tester, router);

    router.push(AppRoutes.learningPlan);
    await tester.pumpAndSettle();
    router.push(AppRoutes.aiRoleplay, extra: AppRoutes.learningPlan);
    await tester.pumpAndSettle();
    router.push(AppRoutes.aiRoleplayResult);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Learning plan screen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
