import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/core/widgets/lexi_stat_grid.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('Vocabulary CRUD flow works end-to-end with LearningRepository', (
    WidgetTester tester,
  ) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        owner: kDefaultLocalOwnerId,
      );
    });
    addTearDown(() async {
      await tester.runAsync(() => db.close());
    });

    Future<void> settleAsync() async {
      for (var i = 0; i < 15; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          learningDatabaseProvider.overrideWith((ref) async => db),
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        ],
        child: const LexiApp(),
      ),
    );

    // Wait for splash -> login -> continue as guest
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục không cần tài khoản'));
    await tester.pumpAndSettle();

    // Navigate to Vocabulary tab (09)
    await tester.tap(find.text('Từ vựng'));
    await settleAsync();
    expect(find.text('Kho từ vựng đang trống'), findsOneWidget);

    // Create a new flashcard (08)
    await tester.tap(find.text('Thêm từ mới'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'resilient');
    await tester.enterText(find.byType(TextField).at(1), 'kiên cường');
    await tester.enterText(find.byType(TextField).at(2), '/rɪˈzɪl.i.ənt/');
    await tester.ensureVisible(find.text('Lưu thẻ từ'));
    await tester.tap(find.text('Lưu thẻ từ'));
    await settleAsync();

    // Verify listed in Vocabulary Library
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('kiên cường'), findsOneWidget);

    // Open Detail (10)
    await tester.tap(find.byType(WordListCard).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Chi tiết từ vựng'), findsOneWidget);
    expect(find.text('Chỉnh sửa thẻ từ'), findsOneWidget);

    // Delete with confirmation AlertDialog
    await tester.ensureVisible(find.text('Xóa từ'));
    await tester.tap(find.text('Xóa từ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Xóa từ vựng?'), findsOneWidget);
    await tester.tap(find.text('Xóa'));
    await settleAsync();

    // Back to Empty State
    expect(find.text('Kho từ vựng đang trống'), findsOneWidget);
  });
}
