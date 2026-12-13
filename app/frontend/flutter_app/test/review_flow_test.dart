import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/network/token_storage.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/features/auth/application/auth_controller.dart';
import 'package:flutter_app/src/features/vocabulary/application/vocabulary_controller.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('Home, Learning Plan, and Review SRS flow complete cleanly', (
    WidgetTester tester,
  ) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        owner: kDefaultLocalOwnerId,
      );
      final repo = LearningRepository(db);
      final deckId = await repo.create('deck', {'name': 'Default'});
      await repo.create('card', {
        'deck_id': deckId,
        'word': 'serendipity',
        'meaning': 'sự tình cờ may mắn',
        'phonetic': '/ˌser.ənˈdɪp.ə.ti/',
        'tags': const ['Đến hạn'],
      });
    });
    addTearDown(() async {
      await tester.runAsync(() => db.close());
    });

    Future<void> settleAsync() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 40));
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

    // Splash -> Login -> Guest -> Home
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục không cần tài khoản'));
    await settleAsync();

    // Home displays updated Hero Card and 3 Action Cards (including AI Roleplay)
    expect(find.text('Sẵn sàng học hôm nay?'), findsOneWidget);
    expect(find.text('Luyện hội thoại với AI'), findsOneWidget);
    expect(find.text('serendipity'), findsOneWidget);

    // Open Learning Plan and toggle step 1
    await tester.tap(find.text('Xem kế hoạch học'));
    await tester.pumpAndSettle();
    expect(find.text('1. Quét từ mới'), findsOneWidget);
    await tester.tap(find.text('Đánh dấu').first);
    await tester.pumpAndSettle();
    expect(find.text('Xong'), findsOneWidget);

    // Back to Home
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // Open Review Session (11)
    await tester.ensureVisible(find.text('Ôn tập từ vựng'));
    await tester.tap(find.text('Ôn tập từ vựng'));
    await settleAsync();
    expect(find.text('Ôn tập hôm nay'), findsOneWidget);
    expect(find.text('serendipity'), findsOneWidget);

    // Flip card
    await tester.tap(find.text('serendipity'));
    await tester.pumpAndSettle();
    expect(find.text('sự tình cờ may mắn'), findsOneWidget);

    // Rate card -> Review Result (12)
    await tester.ensureVisible(find.text('Tốt'));
    await tester.tap(find.text('Tốt'));
    await settleAsync();
    expect(find.text('Làm tốt lắm!'), findsOneWidget);
    expect(find.text('Về trang chủ'), findsOneWidget);
    expect(
      find.text('Guest: tiến độ và lượt ôn được lưu riêng trên thiết bị này.'),
      findsOneWidget,
    );
    final events = await tester.runAsync(
      () => db.sql.query(
        'review_events',
        where: 'owner=?',
        whereArgs: [kDefaultLocalOwnerId],
      ),
    );
    expect(events, hasLength(1));
    expect(events!.single['quality'], 4);
    expect(events.single['sync_status'], 'pending');
  });
}
