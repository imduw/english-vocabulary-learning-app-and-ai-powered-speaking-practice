import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_app/src/data/local/app_database.dart';
import 'package:flutter_app/src/data/progress/progress_api_client.dart';
import 'package:flutter_app/src/data/progress/progress_repository.dart';
import 'package:flutter_app/src/data/progress/progress_sync_worker.dart';
import 'package:flutter_app/src/data/repositories/learning_repository.dart';
import 'package:flutter_app/src/data/sync/retry_policy.dart';
import 'package:flutter_app/src/data/sync/sync_api_client.dart';
import 'package:flutter_app/src/data/sync/sync_queue.dart';
import 'package:flutter_app/src/data/sync/sync_worker.dart';

Future<AppDatabase> openDatabase(String path, String owner) => AppDatabase.open(
  factory: databaseFactoryFfiNoIsolate,
  path: p.absolute(path),
  owner: owner,
  schemaVersion: 3,
  wal: true,
  singleInstance: false,
);

AccessSession session(String owner, String token) =>
    AccessSession(owner: owner, accessToken: token);

Future<SyncStatus> syncLearning(
  AppDatabase db,
  Uri origin,
  String token,
) async {
  final api = SyncApiClient(
    baseUri: origin,
    owner: db.owner,
    allowDevelopmentHttp: true,
    session: () async => session(db.owner, token),
  );
  try {
    final worker = SyncWorker(queue: SyncQueue(db), api: api);
    final status = await worker.run();
    if (status != SyncStatus.synced) {
      throw StateError('Learning sync did not finish: $status');
    }
    return status;
  } finally {
    api.close();
  }
}

ProgressApiClient progressApi(String owner, String token, Uri origin) =>
    ProgressApiClient(
      baseUri: origin,
      owner: owner,
      allowDevelopmentHttp: true,
      session: () async => session(owner, token),
    );

ProgressSyncWorker progressWorker(AppDatabase db, String token, Uri origin) =>
    ProgressSyncWorker(
      repository: ProgressRepository(db),
      api: progressApi(db.owner, token, origin),
      isCurrent: () => true,
      retry: RetryPolicy(random: Random(4)),
    );

Future<Json> localEvent(AppDatabase db, String id) async {
  final rows = await db.sql.query(
    'review_events',
    where: 'owner=? AND id=?',
    whereArgs: [db.owner, id],
  );
  if (rows.length != 1) throw StateError('Expected one local review event');
  return Map<String, dynamic>.from(rows.single);
}

Future<void> runMain(Map<String, String> args) async {
  final owner = args['owner']!,
      token = args['token']!,
      origin = Uri.parse(args['origin']!),
      databasePath = args['database']!,
      deckId = args['deck']!,
      cardId = args['card']!,
      eventId = args['event']!;
  final db = await openDatabase(databasePath, owner);
  try {
    final learning = LearningRepository(db);
    await learning.create('deck', {
      'name': 'Progress acceptance deck',
    }, id: deckId);
    await learning.create('card', {
      'deck_id': deckId,
      'word': 'acceptance-${eventId.substring(0, 8)}',
      'meaning': 'local PostgreSQL integration fixture',
    }, id: cardId);
    await learning.recordReview(
      eventId: eventId,
      cardId: cardId,
      quality: 4,
      score: 80,
      reviewedAt: DateTime.now().toUtc(),
      timezone: 'Asia/Ho_Chi_Minh',
    );
    final learningStatus = await syncLearning(db, origin, token);
    final outboxCount = await SyncQueue(db).length;
    if (outboxCount != 0) throw StateError('Learning mutations remain pending');

    final worker = progressWorker(db, token, origin);
    final first = await worker.run();
    final firstAttempts = (await localEvent(db, eventId))['attempts'] as int;
    var finalStatus = first;
    if (first == ProgressSyncResult.deferred &&
        args['drop-response'] == 'true') {
      await ProgressRepository(db).retryNow();
      finalStatus = await worker.run();
    }
    if (finalStatus != ProgressSyncResult.synced) {
      throw StateError('Progress sync did not finish: $finalStatus');
    }
    final event = await localEvent(db, eventId);
    final cursor = await ProgressRepository(db).changesCursor();
    final history = await ProgressRepository(db).cachedHistory();
    final summary = await ProgressRepository(db).cachedSummary();
    if (event['sync_status'] != 'synced' ||
        event['sequence'] == null ||
        cursor == null ||
        !history.any((item) => item['id'] == eventId) ||
        summary == null) {
      throw StateError('ACK, changes cursor, or progress cache is missing');
    }
    stdout.writeln(
      jsonEncode({
        'mode': 'main',
        'owner': owner,
        'deck': deckId,
        'card': cardId,
        'event': eventId,
        'card_id': event['card_id'],
        'quality': event['quality'],
        'score': event['score'],
        'reviewed_at': event['reviewed_at'],
        'timezone_at_review': event['timezone_at_review'],
        'algorithm_version': event['algorithm_version'],
        'learning_status': learningStatus.name,
        'learning_outbox_after_ack': outboxCount,
        'first_progress_status': first.name,
        'first_attempts': firstAttempts,
        'final_progress_status': finalStatus.name,
        'local_sync_status': event['sync_status'],
        'sequence': event['sequence'],
        'cursor': cursor,
        'cursor_present': cursor.isNotEmpty,
        'history_contains_event': history.any((item) => item['id'] == eventId),
        'summary_total_reviews': summary['total_reviews'],
      }),
    );
    worker.api.close();
  } finally {
    await db.close();
  }
}

Future<void> runEnqueue(Map<String, String> args) async {
  final owner = args['owner']!,
      token = args['token']!,
      origin = Uri.parse(args['origin']!),
      databasePath = args['database']!,
      cardId = args['card']!,
      eventId = args['event']!;
  final db = await openDatabase(databasePath, owner);
  try {
    await LearningRepository(db).recordReview(
      eventId: eventId,
      cardId: cardId,
      quality: 5,
      reviewedAt: DateTime.now().toUtc(),
      timezone: 'Asia/Ho_Chi_Minh',
    );
    final learningStatus = await syncLearning(db, origin, token);
    final event = await localEvent(db, eventId);
    if (event['sync_status'] != 'pending' || await SyncQueue(db).length != 0) {
      throw StateError('Expected a pending review after learning ACK');
    }
    stdout.writeln(
      jsonEncode({
        'mode': 'enqueue',
        'owner': owner,
        'event': eventId,
        'card_id': event['card_id'],
        'quality': event['quality'],
        'score': event['score'],
        'reviewed_at': event['reviewed_at'],
        'timezone_at_review': event['timezone_at_review'],
        'algorithm_version': event['algorithm_version'],
        'learning_status': learningStatus.name,
        'local_sync_status': event['sync_status'],
        'attempts': event['attempts'],
      }),
    );
  } finally {
    await db.close();
  }
}

Future<void> runResume(Map<String, String> args) async {
  final owner = args['owner']!,
      token = args['token']!,
      origin = Uri.parse(args['origin']!),
      databasePath = args['database']!,
      eventId = args['event']!;
  final db = await openDatabase(databasePath, owner);
  final worker = progressWorker(db, token, origin);
  try {
    final before = await localEvent(db, eventId);
    final status = await worker.run();
    final after = await localEvent(db, eventId);
    final cursor = await ProgressRepository(db).changesCursor();
    stdout.writeln(
      jsonEncode({
        'mode': 'resume',
        'owner': owner,
        'event': eventId,
        'before_restart_status': before['sync_status'],
        'progress_status': status.name,
        'local_sync_status': after['sync_status'],
        'sequence': after['sequence'],
        'cursor_present': cursor != null && cursor.isNotEmpty,
      }),
    );
    if (status != ProgressSyncResult.synced ||
        after['sync_status'] != 'synced' ||
        after['sequence'] == null ||
        cursor == null) {
      throw StateError('Pending event did not survive restart and ACK');
    }
  } finally {
    worker.api.close();
    await db.close();
  }
}

Future<void> runRetry(Map<String, String> args) async {
  final owner = args['owner']!,
      token = args['token']!,
      origin = Uri.parse(args['origin']!),
      databasePath = args['database']!,
      eventId = args['event']!;
  final db = await openDatabase(databasePath, owner);
  final worker = progressWorker(db, token, origin);
  try {
    final result = await worker.run();
    final event = await localEvent(db, eventId);
    final dueAt = event['next_attempt_ms'] as int;
    if (result != ProgressSyncResult.deferred ||
        event['sync_status'] != 'pending' ||
        event['attempts'] != 1 ||
        dueAt - DateTime.now().millisecondsSinceEpoch < 800) {
      throw StateError(
        'Retry queue state: result=$result status=${event['sync_status']} attempts=${event['attempts']} delayMs=${dueAt - DateTime.now().millisecondsSinceEpoch}',
      );
    }
    stdout.writeln(
      jsonEncode({
        'phase': 'retry_deferred',
        'owner': owner,
        'event': eventId,
        'progress_status': result.name,
        'local_sync_status': event['sync_status'],
        'attempts': event['attempts'],
        'retry_delay_ms': dueAt - DateTime.now().millisecondsSinceEpoch,
      }),
    );
    await stdin.transform(utf8.decoder).transform(const LineSplitter()).first;
    final remaining = dueAt - DateTime.now().millisecondsSinceEpoch;
    if (remaining > 0) {
      await Future<void>.delayed(Duration(milliseconds: remaining));
    }
    final retryResult = await worker.run();
    final finalEvent = await localEvent(db, eventId);
    final cursor = await ProgressRepository(db).changesCursor();
    stdout.writeln(
      jsonEncode({
        'phase': 'retry_completed',
        'owner': owner,
        'event': eventId,
        'progress_status': retryResult.name,
        'local_sync_status': finalEvent['sync_status'],
        'sequence': finalEvent['sequence'],
        'cursor_present': cursor != null && cursor.isNotEmpty,
      }),
    );
    if (retryResult != ProgressSyncResult.synced ||
        finalEvent['sync_status'] != 'synced') {
      throw StateError('Review did not sync after Retry-After elapsed');
    }
  } finally {
    worker.api.close();
    await db.close();
  }
}

Future<void> runIsolation(Map<String, String> args) async {
  final owner = args['owner']!,
      token = args['token']!,
      origin = Uri.parse(args['origin']!),
      foreignCard = args['foreign-card']!,
      foreignEvent = args['foreign-event']!,
      foreignCursor = args['foreign-cursor']!;
  final api = progressApi(owner, token, origin);
  try {
    final history = await api.getHistory(limit: 100);
    final summary = await api.getSummary();
    int? foreignReviewStatus;
    final reviewedAt = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().toUtc().millisecondsSinceEpoch,
      isUtc: true,
    ).toIso8601String();
    try {
      await api.submitReview({
        'id': foreignEvent,
        'card_id': foreignCard,
        'quality': 4,
        'score': 70,
        'reviewed_at': reviewedAt,
        'timezone_at_review': 'Asia/Ho_Chi_Minh',
        'algorithm_version': 'sm2-v1',
      });
    } on SyncFailure catch (error) {
      foreignReviewStatus = error.status;
    }
    int? foreignCursorStatus;
    try {
      await api.getChanges(foreignCursor);
    } on SyncFailure catch (error) {
      foreignCursorStatus = error.status;
    }
    stdout.writeln(
      jsonEncode({
        'mode': 'isolation',
        'owner': owner,
        'own_history_count': history.length,
        'foreign_card_history_count': history
            .where((event) => event['card_id'] == foreignCard)
            .length,
        'summary_total_reviews': summary['total_reviews'],
        'foreign_review_status': foreignReviewStatus,
        'foreign_cursor_status': foreignCursorStatus,
      }),
    );
    if (foreignReviewStatus != 404 || foreignCursorStatus != 422) {
      throw StateError(
        'Backend foreign access statuses: review=$foreignReviewStatus cursor=$foreignCursorStatus',
      );
    }
  } finally {
    api.close();
  }
}

Future<void> main() async {
  sqfliteFfiInit();
  final encoded = Platform.environment['CAM_PROGRESS_ACCEPTANCE_ARGS'];
  if (encoded == null) throw StateError('Acceptance arguments are missing');
  final args = Map<String, String>.from(jsonDecode(encoded) as Map);
  switch (args['mode']) {
    case 'main':
      await runMain(args);
      break;
    case 'enqueue':
      await runEnqueue(args);
      break;
    case 'resume':
      await runResume(args);
      break;
    case 'retry':
      await runRetry(args);
      break;
    case 'isolation':
      await runIsolation(args);
      break;
    default:
      throw ArgumentError('Unknown acceptance mode');
  }
}
