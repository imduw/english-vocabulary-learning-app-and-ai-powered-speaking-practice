import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/speaking/application/speaking_controller.dart';
import 'package:flutter_app/src/features/speaking/data/speaking_audio_service.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'Speaking, AI Roleplay, Profile, Edit Profile, and Settings work',
    (WidgetTester tester) async {
      final audio = _FakeSpeakingAudioService();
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
            speakingAudioServiceProvider.overrideWithValue(audio),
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

      await tester.tap(find.text('Bắt đầu nói'));
      await tester.pumpAndSettle();
      expect(find.text('Dừng ghi âm'), findsOneWidget);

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
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Linh Nguyen'), findsOneWidget);

      await tester.ensureVisible(find.text('Cài đặt'));
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      expect(find.text('Chế độ ngoại tuyến'), findsOneWidget);
      expect(find.text('Đồng bộ đám mây'), findsOneWidget);
    },
  );
}

class _FakeSpeakingAudioService implements SpeakingAudioService {
  void Function(String)? _onResult;
  void Function(String)? _onStatus;

  @override
  Future<bool> initialize({
    required void Function(String) onResult,
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    _onResult = onResult;
    _onStatus = onStatus;
    return true;
  }

  @override
  Future<void> startListening() async {
    _onStatus?.call('listening');
  }

  @override
  Future<void> stopListening() async {
    _onResult?.call('I try to learn something new every day.');
    _onStatus?.call('notListening');
  }

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stopSpeaking() async {}
}
