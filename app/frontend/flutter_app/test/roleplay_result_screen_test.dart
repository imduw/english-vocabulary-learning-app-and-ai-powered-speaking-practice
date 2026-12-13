import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/src/app/route_paths.dart';
import 'package:flutter_app/src/app/router.dart';
import 'package:flutter_app/src/features/ai/data/ai_api_client.dart';
import 'package:flutter_app/src/features/roleplay/application/roleplay_controller.dart';
import 'package:flutter_app/src/features/roleplay/presentation/roleplay_result_screen.dart';

class _CompletedRoleplayController extends RoleplayController {
  @override
  RoleplayState build() => const RoleplayState(
    session: AiRoleplaySession(
      id: 'session-id',
      persona: 'barista',
      level: 'A2',
      status: 'completed',
      messages: [],
      vocabulary: [],
      exchanges: 3,
      maxExchanges: 30,
      updatedAt: '2026-12-13T00:00:00.000Z',
      report: {
        'grammar': {
          'rating': 'developing',
          'comment': 'Luyện thêm thì quá khứ.',
        },
        'vocabulary': {'rating': 'good', 'comment': 'Dùng từ phù hợp.'},
        'coherence': {'rating': 'strong', 'comment': 'Hội thoại mạch lạc.'},
        'grammar_mistakes': [
          {
            'original': 'I go yesterday.',
            'correction': 'I went yesterday.',
            'explanation': 'Dùng thì quá khứ cho hành động đã hoàn tất.',
          },
        ],
        'natural_alternatives': [],
        'encouragement': 'Bạn đang tiến bộ tốt.',
        'next_steps': ['Luyện thêm các động từ bất quy tắc.'],
      },
    ),
  );
}

void main() {
  testWidgets('starting a new roleplay keeps Home in the back stack', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        roleplayControllerProvider.overrideWith(
          _CompletedRoleplayController.new,
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        GoRoute(
          path: AppRoutes.home,
          builder: (_, _) => const Scaffold(body: Text('Home page')),
        ),
        GoRoute(
          path: AppRoutes.aiRoleplay,
          builder: (_, _) => const Scaffold(body: Text('Role-play setup')),
        ),
        GoRoute(
          path: AppRoutes.aiRoleplayResult,
          builder: (_, _) => const AiRoleplayResultScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    router.push(AppRoutes.aiRoleplay);
    await tester.pumpAndSettle();
    router.push(AppRoutes.aiRoleplayResult);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Luyện phiên mới'));
    await tester.pumpAndSettle();
    expect(find.text('Role-play setup'), findsOneWidget);
    expect(container.read(roleplayControllerProvider).session, isNull);
    expect(router.canPop(), isTrue);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('roleplay result is shown on a separate scrollable screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        roleplayControllerProvider.overrideWith(
          _CompletedRoleplayController.new,
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    router.go(AppRoutes.aiRoleplayResult);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bạn đã hoàn thành'), findsOneWidget);
    expect(find.text('Nhận xét buổi luyện'), findsOneWidget);
    expect(find.text('Ngữ pháp'), findsOneWidget);
    expect(find.text('→ I went yesterday.'), findsOneWidget);
    expect(find.text('Luyện phiên mới'), findsOneWidget);
    expect(find.text('Quay lại hội thoại'), findsOneWidget);
    final newSessionButtonPosition = tester.getTopLeft(
      find.text('Luyện phiên mới'),
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Luyện phiên mới')),
      newSessionButtonPosition,
    );
    expect(find.text('Bước tiếp theo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
