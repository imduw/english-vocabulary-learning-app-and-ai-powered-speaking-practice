import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../local/app_database.dart';

class ProgressRepository {
  ProgressRepository(this.store);

  final AppDatabase store;

  Future<int> pendingCount() async {
    final rows = await store.sql.rawQuery(
      "SELECT count(*) AS count FROM review_events WHERE owner=? AND sync_status='pending'",
      [store.owner],
    );
    return rows.single['count'] as int;
  }

  Future<int> localCurrentStreak() async {
    final instant = store.clock();
    final now = instant.toLocal();
    final cutoff = DateTime.fromMillisecondsSinceEpoch(
      instant.toUtc().millisecondsSinceEpoch,
      isUtc: true,
    ).toIso8601String();
    String dayKey(DateTime day) =>
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';
    final rows = await store.sql.rawQuery(
      '''SELECT DISTINCT date(reviewed_at,'localtime') AS day
      FROM review_events WHERE owner=? AND reviewed_at<=?''',
      [store.owner, cutoff],
    );
    final days = rows.map((row) => row['day']).whereType<String>().toSet();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(dayKey(day))) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var count = 0;
    while (days.contains(dayKey(day))) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  Future<List<Json>> pending({required int nowMs, int limit = 64}) async {
    final rows = await store.sql.query(
      'review_events',
      where: "owner=? AND sync_status='pending' AND next_attempt_ms<=? AND blocked_reason IS NULL",
      whereArgs: [store.owner, nowMs],
      orderBy: 'created_at,id',
      limit: limit,
    );
    return rows
        .map(
          (row) => {
            'id': row['id'],
            'card_id': row['card_id'],
            'quality': row['quality'],
            'score': row['score'],
            'reviewed_at': row['reviewed_at'],
            'timezone_at_review': row['timezone_at_review'],
            'algorithm_version': row['algorithm_version'],
            'attempts': row['attempts'],
          },
        )
        .toList();
  }

  Future<void> acknowledge(String id, Json state) async {
    await store.sql.transaction((tx) async {
      final changed = await tx.update(
        'review_events',
        {
          'sync_status': 'synced',
          'server_state': jsonEncode(state),
          'attempts': 0,
          'next_attempt_ms': 0,
          'blocked_reason': null,
        },
        where: "owner=? AND id=? AND sync_status!='blocked'",
        whereArgs: [store.owner, checkedId(id)],
      );
      if (changed != 1) throw StateError('Review receipt is no longer current');
    });
  }

  Future<void> defer(String id, Duration delay) async {
    await store.sql.rawUpdate(
      '''UPDATE review_events SET attempts=attempts+1,next_attempt_ms=?
      WHERE owner=? AND id=? AND sync_status='pending' ''',
      [
        store.clock().millisecondsSinceEpoch + delay.inMilliseconds,
        store.owner,
        checkedId(id),
      ],
    );
  }

  Future<void> block(String id, String reason) async {
    await store.sql.update(
      'review_events',
      {'sync_status': 'blocked', 'blocked_reason': reason},
      where: "owner=? AND id=? AND sync_status='pending'",
      whereArgs: [store.owner, checkedId(id)],
    );
  }

  Future<void> retryNow() async {
    await store.sql.update(
      'review_events',
      {'next_attempt_ms': 0},
      where: "owner=? AND sync_status='pending'",
      whereArgs: [store.owner],
    );
  }

  Future<String?> changesCursor() async {
    final rows = await store.sql.query(
      'progress_cache',
      columns: ['changes_cursor'],
      where: 'owner=?',
      whereArgs: [store.owner],
    );
    return rows.isEmpty ? null : rows.single['changes_cursor'] as String?;
  }

  Future<void> storeChanges(List<Json> events, String cursor) async {
    await store.sql.transaction((tx) async {
      for (final event in events) {
        final id = checkedId(event['id'] as String);
        final eventOwner = event['user_id'];
        if (eventOwner != store.owner) {
          throw const FormatException('Progress event owner mismatch');
        }
        final quality = event['quality'];
        final cardId = event['card_id'];
        final sequence = event['sequence'];
        final reviewedAt = event['reviewed_at'];
        final receivedAt = event['received_at'];
        final timezone = event['timezone_at_review'];
        if (quality is! int ||
            quality < 0 ||
            quality > 5 ||
            cardId is! String ||
            sequence is! String ||
            !RegExp(r'^\d{1,19}$').hasMatch(sequence) ||
            reviewedAt is! String ||
            receivedAt is! String ||
            timezone is! String ||
            event['algorithm_version'] != 'sm2-v1') {
          throw const FormatException('Invalid progress change event');
        }
        final score = event['score'];
        if (score != null && (score is! int || score < 0 || score > 100)) {
          throw const FormatException('Invalid progress event score');
        }
        final existing = await tx.query(
          'review_events',
          where: 'owner=? AND id=?',
          whereArgs: [store.owner, id],
        );
        if (existing.isEmpty) {
          await tx.insert('review_events', {
            'owner': store.owner,
            'id': id,
            'card_id': checkedId(cardId),
            'quality': quality,
            'score': score,
            'reviewed_at': reviewedAt,
            'timezone_at_review': timezone,
            'algorithm_version': 'sm2-v1',
            'sync_status': 'synced',
            'sequence': sequence,
            'received_at': receivedAt,
            'created_at': receivedAt,
          });
        } else {
          await tx.update(
            'review_events',
            {
              'sync_status': existing.single['sync_status'] == 'blocked'
                  ? 'blocked'
                  : 'synced',
              'sequence': sequence,
              'received_at': receivedAt,
            },
            where: 'owner=? AND id=?',
            whereArgs: [store.owner, id],
          );
        }
      }
      final previous = await tx.query(
        'progress_cache',
        where: 'owner=?',
        whereArgs: [store.owner],
      );
      await tx.insert('progress_cache', {
        'owner': store.owner,
        'changes_cursor': cursor,
        'summary': previous.isEmpty ? null : previous.single['summary'],
        'history': previous.isEmpty ? null : previous.single['history'],
        'updated_at': store.now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> storeSnapshot({
    required Json summary,
    required List<Json> history,
  }) async {
    await store.sql.transaction((tx) async {
      final previous = await tx.query(
        'progress_cache',
        columns: ['changes_cursor'],
        where: 'owner=?',
        whereArgs: [store.owner],
      );
      await tx.insert('progress_cache', {
        'owner': store.owner,
        'changes_cursor': previous.isEmpty
            ? null
            : previous.single['changes_cursor'],
        'summary': jsonEncode(summary),
        'history': jsonEncode(history),
        'updated_at': store.now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      for (final event in history) {
        await tx.update(
          'review_events',
          {'sync_status': 'synced'},
          where: 'owner=? AND id=? AND sync_status!=?',
          whereArgs: [store.owner, event['id'], 'blocked'],
        );
      }
    });
  }

  Future<Json?> cachedSummary() async {
    final rows = await store.sql.query(
      'progress_cache',
      columns: ['summary'],
      where: 'owner=?',
      whereArgs: [store.owner],
    );
    final value = rows.isEmpty ? null : rows.single['summary'];
    return value == null ? null : Json.from(jsonDecode(value as String) as Map);
  }

  Future<List<Json>> cachedHistory() async {
    final rows = await store.sql.query(
      'progress_cache',
      columns: ['history'],
      where: 'owner=?',
      whereArgs: [store.owner],
    );
    final value = rows.isEmpty ? null : rows.single['history'];
    if (value == null) return const [];
    return (jsonDecode(value as String) as List)
        .map((item) => Json.from(item as Map))
        .toList();
  }

  Future<List<Json>> recentEvents({int limit = 10}) async {
    final rows = await store.sql.query(
      'review_events',
      where: 'owner=?',
      whereArgs: [store.owner],
      orderBy: 'reviewed_at DESC,id',
      limit: limit,
    );
    return rows
        .map(
          (row) => {
            'id': row['id'],
            'card_id': row['card_id'],
            'quality': row['quality'],
            'reviewed_at': row['reviewed_at'],
            'sync_status': row['sync_status'],
          },
        )
        .toList();
  }
}
