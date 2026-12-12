import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'OCR Scan, inline edit, and Word Detail Bottom Sheet flow works',
    (WidgetTester tester) async {
      late AppDatabase db;
      await tester.runAsync(() async {
        db = await AppDatabase.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          owner: kDefaultLocalOwnerId,
        );
      });
      addTearDown(() async {
        await tester.runAsync(() => db.close());
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            learningDatabaseProvider.overrideWith((ref) async => db),
            tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
          ],
          child: const LexiApp(),
        ),
      );

      // Splash -> Login -> Guest -> Home
      await tester.pump(const Duration(milliseconds: 950));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục không cần tài khoản'));
      await tester.pumpAndSettle();

      // Open OCR Scan (05)
      await tester.tap(find.text('Quét văn bản thực tế'));
      await tester.pumpAndSettle();
      expect(find.text('Quét văn bản'), findsOneWidget);

      // Capture -> OCR Result (06)
      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Văn bản đã nhận diện'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);

      // Inline Edit OCR text
      await tester.ensureVisible(find.text('Chỉnh sửa văn bản'));
      await tester.tap(find.text('Chỉnh sửa văn bản'));
      await tester.pumpAndSettle();
      expect(find.text('Xong'), findsOneWidget);
      expect(find.text('Hủy'), findsOneWidget);
      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();

      // Open Word Detail Bottom Sheet (07)
      await tester.tap(find.text('curious'));
      await tester.pumpAndSettle();
      expect(find.text('Chi tiết từ vựng'), findsOneWidget);
      expect(find.text('tò mò, ham tìm hiểu'), findsNWidgets(2));
      expect(find.text('Lưu vào kho từ vựng'), findsOneWidget);

      // Close Bottom Sheet
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Văn bản đã nhận diện'), findsOneWidget);
    },
  );
}
