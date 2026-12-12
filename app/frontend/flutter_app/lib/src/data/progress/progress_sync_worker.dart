import 'dart:math';

import '../local/app_database.dart';
import '../sync/retry_policy.dart';
import '../sync/sync_api_client.dart';
import 'progress_api_client.dart';
import 'progress_repository.dart';

enum ProgressSyncResult { synced, deferred, authRequired, blocked, stopped }

class ProgressSyncWorker {
  ProgressSyncWorker({
    required this.repository,
    required this.api,
    required this.isCurrent,
    RetryPolicy? retry,
    DateTime Function()? clock,
  }) : retry = retry ?? RetryPolicy(random: Random()),
       clock = clock ?? DateTime.now;

  final ProgressRepository repository;
  final ProgressApiClient api;
  final bool Function() isCurrent;
  final RetryPolicy retry;
  final DateTime Function() clock;

  Future<ProgressSyncResult> run() async {
    if (!isCurrent()) return ProgressSyncResult.stopped;
    final events = await repository.pending(
      nowMs: clock().millisecondsSinceEpoch,
    );
    for (final event in events) {
      if (!isCurrent()) return ProgressSyncResult.stopped;
      try {
        final payload = Map<String, dynamic>.from(event)..remove('attempts');
        final state = await api.submitReview(payload);
        if (!isCurrent()) return ProgressSyncResult.stopped;
        await repository.acknowledge(event['id'] as String, state);
      } on SyncFailure catch (error) {
        if (error.status == 401 || error.status == 403) {
          return ProgressSyncResult.authRequired;
        }
        if (error.retryable) {
          await repository.defer(
            event['id'] as String,
            retry.delay(
              (event['attempts'] as int) + 1,
              retryAfter: error.retryAfter,
            ),
          );
          return ProgressSyncResult.deferred;
        }
        await repository.block(event['id'] as String, error.code);
        return ProgressSyncResult.blocked;
      } on FormatException {
        await repository.block(event['id'] as String, 'invalid_response');
        return ProgressSyncResult.blocked;
      }
    }

    var cursor = await repository.changesCursor();
    for (var pageNumber = 0; pageNumber < 20; pageNumber++) {
      if (!isCurrent()) return ProgressSyncResult.stopped;
      try {
        final page = await api.getChanges(cursor);
        if (!isCurrent()) return ProgressSyncResult.stopped;
        cursor = page['next_cursor'] as String;
        await repository.storeChanges(
          (page['events'] as List).cast<Json>(),
          cursor,
        );
        if (page['has_more'] != true) break;
        if (pageNumber == 19) return ProgressSyncResult.deferred;
      } on SyncFailure catch (error) {
        if (error.status == 401 || error.status == 403) {
          return ProgressSyncResult.authRequired;
        }
        return error.retryable
            ? ProgressSyncResult.deferred
            : ProgressSyncResult.blocked;
      } on FormatException {
        return ProgressSyncResult.blocked;
      }
    }
    if (!isCurrent()) return ProgressSyncResult.stopped;
    try {
      final summary = await api.getSummary();
      if (!isCurrent()) return ProgressSyncResult.stopped;
      final history = await api.getHistory();
      if (!isCurrent()) return ProgressSyncResult.stopped;
      await repository.storeSnapshot(summary: summary, history: history);
    } on SyncFailure catch (error) {
      if (error.status == 401 || error.status == 403) {
        return ProgressSyncResult.authRequired;
      }
      return error.retryable
          ? ProgressSyncResult.deferred
          : ProgressSyncResult.blocked;
    } on FormatException {
      return ProgressSyncResult.blocked;
    }

    return await repository.pendingCount() == 0
        ? ProgressSyncResult.synced
        : ProgressSyncResult.deferred;
  }
}
