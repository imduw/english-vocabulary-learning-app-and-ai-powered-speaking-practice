import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/src/app/app.dart';

void main() {
  testWidgets('Splash navigates to 3-page Onboarding, Login, Guest, and Home', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: LexiApp()));

    // Splash visible initially
    expect(find.text('Học từ vựng qua ngữ cảnh.'), findsOneWidget);

    // Wait for splash timer (900ms) -> Onboarding page 1
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();

    expect(find.text('01 / 03'), findsOneWidget);
    expect(find.text('Học từ thế giới quanh bạn'), findsOneWidget);

    // Next -> page 2
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('02 / 03'), findsOneWidget);

    // Next -> page 3
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('03 / 03'), findsOneWidget);

    // Start -> Login
    await tester.tap(find.text('Bắt đầu ngay'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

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

    // Navigate to Learning Plan
    await tester.tap(find.text('Xem kế hoạch học'));
    await tester.pumpAndSettle();
    expect(find.text('Kế hoạch học tập'), findsOneWidget);
  });
}
