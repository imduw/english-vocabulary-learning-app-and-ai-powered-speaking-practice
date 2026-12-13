import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';

void main() {
  testWidgets('Splash opens Login first, then allows Guest and Home', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        ],
        child: const LexiApp(),
      ),
    );

    // Splash visible initially
    expect(find.text('Học từ vựng qua ngữ cảnh.'), findsOneWidget);

    // Wait for splash timer (900ms) -> Login
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('Đăng nhập để đồng bộ tiến độ'), findsNothing);
    expect(find.text('Lexi.', findRichText: true), findsOneWidget);
    expect(
      find.text('Nếu bạn không muốn tạo tài khoản của Lexi'),
      findsOneWidget,
    );

    // Open Register & go back via LexiAppBar back button
    await tester.tap(find.text('Tạo tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('Đăng ký tài khoản'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // Continue as Guest -> Home
    await tester.tap(find.text('Tiếp tục không cần tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('Sẵn sàng học hôm nay?'), findsOneWidget);
    expect(find.text('STREAK'), findsOneWidget);
    expect(find.textContaining('🔥'), findsNothing);

    // Navigate to Learning Plan
    await tester.tap(find.text('Xem kế hoạch học'));
    await tester.pumpAndSettle();
    expect(find.text('Kế hoạch học tập'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Đăng ký tài khoản'));
    expect(find.text('Đăng nhập tài khoản'), findsOneWidget);
    expect(find.text('Đăng ký tài khoản'), findsOneWidget);

    await tester.tap(find.text('Đăng ký tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('Tạo tài khoản'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập tài khoản'), findsOneWidget);

    await tester.ensureVisible(find.text('Cài đặt'));
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập tài khoản'), findsNothing);
    expect(find.text('Đăng ký tài khoản'), findsNothing);
  });

  testWidgets('Profile exposes logout for a restored account', (
    WidgetTester tester,
  ) async {
    final storage = InMemoryTokenStorage();
    await storage.write(
      StoredAuthSession(
        userId: '12345678-1234-1234-1234-123456789abc',
        accessToken: 'test-access-token',
        refreshToken: 'test-refresh-token',
        email: 'learner@example.com',
        name: 'Learner',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: const LexiApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng xuất'), findsOneWidget);
    expect(find.text('learner@example.com'), findsOneWidget);
  });
}
