import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/speech/application/speech_providers.dart';
import 'package:flutter_app/src/features/speech/application/speech_session.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

import 'speech/speech_fakes.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'Speaking, AI Roleplay, Profile, Edit Profile, and Settings work',
    (WidgetTester tester) async {
      late AppDatabase db;
      await tester.runAsync(() async {
        db = await AppDatabase.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          owner: kDefaultLocalOwnerId,
        );
      });
      await tester.runAsync(() async {
        final repository = LearningRepository(db);
        final deckId = await repository.create('deck', {'name': 'Luyện nói'});
        await repository.create('card', {
          'deck_id': deckId,
          'word': 'evening',
          'meaning': 'buổi tối',
          'source_sentence': 'I enjoy reading books in the evening.',
        });
      });
      addTearDown(() async {
        await tester.runAsync(() => db.close());
      });
      final capture = FakeCapture();
      final transcriber = FakeTranscriber();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            learningDatabaseProvider.overrideWith((ref) async => db),
            tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
            speechSessionFactoryProvider.overrideWithValue(
              () => SpeechSession(
                permission: FakePermission(),
                capture: capture,
                connect: connectTo(transcriber),
              ),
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

      // 1. Open AI Roleplay (15) from Home
      await tester.ensureVisible(find.text('Luyện hội thoại với AI'));
      await tester.tap(find.text('Luyện hội thoại với AI'));
      await tester.pumpAndSettle();
      expect(find.text('Cần đăng nhập để luyện với AI'), findsOneWidget);
      expect(find.text('Đăng nhập'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // 2. Open Learning Plan -> Speaking (13) -> Stop -> "Xem đánh giá" -> (14)
      await tester.ensureVisible(find.text('Xem kế hoạch học'));
      await tester.tap(find.text('Xem kế hoạch học'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Luyện nói').last);
      await tester.tap(find.text('Luyện nói').last);
      await tester.pumpAndSettle();
      expect(find.text('Bắt đầu nói'), findsOneWidget);
      expect(find.text('Anh - Anh'), findsOneWidget);
      expect(
        find.text('“I enjoy reading books in the evening.”'),
        findsOneWidget,
      );
      expect(find.byType(DropdownButton<String>), findsNothing);

      await tester.tap(find.text('Bắt đầu nói'));
      await tester.pumpAndSettle();
      expect(find.text('Dừng ghi âm'), findsOneWidget);
      capture.speak(500);

      await tester.tap(find.text('Dừng ghi âm'));
      await tester.pumpAndSettle();
      // Stays on 13 and shows "Xem đánh giá" button
      expect(find.text('Xem đánh giá'), findsOneWidget);

      await tester.ensureVisible(find.text('Xem đánh giá'));
      await tester.tap(find.text('Xem đánh giá'));
      await tester.pumpAndSettle();
      expect(find.text('Kết quả luyện nói'), findsOneWidget);
      expect(find.text('Đối chiếu từng từ'), findsOneWidget);

      await tester.ensureVisible(find.text('Hoàn thành'));
      await tester.tap(find.text('Hoàn thành'));
      await tester.pumpAndSettle();

      // 3. Open Profile (16) -> Edit Profile (EP) -> Settings (17)
      await tester.tap(find.text('Cá nhân'));
      await tester.pumpAndSettle();
      expect(find.text('Khách'), findsOneWidget);

      await tester.tap(find.text('Chỉnh sửa hồ sơ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Linh Nguyen');
      await tester.enterText(find.byType(TextField), 'Khách');
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Thay đổi chưa được lưu'), findsNothing);

      await tester.tap(find.text('Chỉnh sửa hồ sơ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Linh Nguyen');
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Linh Nguyen'), findsOneWidget);

      await tester.ensureVisible(find.text('Cài đặt'));
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      expect(find.text('Chế độ ngoại tuyến'), findsOneWidget);
      expect(find.text('Đồng bộ đám mây'), findsOneWidget);
      expect(find.text('Đăng nhập để đồng bộ'), findsOneWidget);
      expect(find.textContaining('72 MB'), findsNothing);
      expect(find.text('Giao diện sáng'), findsOneWidget);
      expect(find.text('Giao diện tối'), findsOneWidget);
      expect(find.text('Tự động theo giao diện thiết bị'), findsOneWidget);

      await tester.tap(find.text('Tối'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Cài đặt'))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.text('Sáng'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Cài đặt'))).brightness,
        Brightness.light,
      );
      await tester.tap(find.text('Theo hệ thống'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Cài đặt'))).brightness,
        Brightness.light,
      );
    },
  );
}
