import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/app/route_paths.dart';
import 'package:flutter_app/src/app/router.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/ocr/application/ocr_controller.dart';
import 'package:flutter_app/src/features/ocr/data/ocr_capture_service.dart';
import 'package:flutter_app/src/features/ocr/presentation/ocr_scan_screen.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

class _FakeOcrCaptureService implements OcrCaptureService {
  @override
  Future<void> dispose() async {}

  @override
  Future<String?> pickAndRecognizeFromGallery() async => null;

  @override
  Future<bool> requestCameraPermission() async => true;

  @override
  Future<String> recognizeFromFile(String filePath) async =>
      'The best way to learn is to stay curious. Every small discovery can lead to a new opportunity. Be consistent and enjoy the journey.';
}

void main() {
  sqfliteFfiInit();

  testWidgets(
    'OCR Scan, inline edit, and Word Detail Bottom Sheet flow works',
    (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;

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
            ocrCaptureServiceProvider.overrideWithValue(
              _FakeOcrCaptureService(),
            ),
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
      expect(find.textContaining('The best way to learn'), findsNothing);
      expect(
        find.text('Camera chỉ khả dụng trên ứng dụng Android hoặc iOS.'),
        findsOneWidget,
      );
      debugDefaultTargetPlatformOverride = null;

      final scanContext = tester.element(find.byType(OcrScanScreen));
      final cameraButton = tester.widget<InkWell>(
        find
            .ancestor(
              of: find.byIcon(Icons.photo_camera_rounded),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(cameraButton.onTap, isNull);

      // Simulate successful local recognition before opening the result screen.
      final container = ProviderScope.containerOf(scanContext);
      final recognized = await tester.runAsync(
        () => container
            .read(ocrControllerProvider.notifier)
            .processImagePath('test-image.jpg'),
      );
      expect(recognized, isTrue);
      container.read(appRouterProvider).push(AppRoutes.ocrResult);
      await tester.pumpAndSettle();
      expect(find.text('Văn bản đã nhận diện'), findsOneWidget);
      expect(find.text('0 selected'), findsOneWidget);
      container
          .read(ocrControllerProvider.notifier)
          .toggleWordSelection('curious');
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);

      // Inline Edit OCR text
      await tester.ensureVisible(find.text('Chỉnh sửa văn bản'));
      await tester.tap(find.text('Chỉnh sửa văn bản'));
      await tester.pumpAndSettle();
      expect(find.text('Xong'), findsOneWidget);
      expect(find.text('Hủy'), findsOneWidget);
      await tester.ensureVisible(find.text('Xong'));
      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();

      // Open Word Detail Bottom Sheet (07)
      await tester.ensureVisible(find.text('curious').first);
      await tester.tap(find.text('curious'));
      await tester.pumpAndSettle();
      expect(find.text('Chi tiết từ vựng'), findsOneWidget);
      expect(find.text('tò mò, ham tìm hiểu'), findsOneWidget);
      expect(find.text('Chỉnh sửa'), findsOneWidget);
      expect(find.text('Chọn'), findsWidgets);

      await tester.ensureVisible(find.text('Chỉnh sửa'));
      await tester.tap(find.text('Chỉnh sửa'));
      await tester.pumpAndSettle();
      expect(find.text('Thẻ từ mới'), findsOneWidget);
      expect(find.text('Chọn'), findsOneWidget);
    },
  );
}
