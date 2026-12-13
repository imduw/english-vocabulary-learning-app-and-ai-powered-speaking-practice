import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../data/offline_learning_session.dart';
import '../../../data/sync/sync_api_client.dart';
import '../../../data/sync/sync_worker.dart';
import '../../auth/application/auth_controller.dart';
import '../../vocabulary/application/vocabulary_controller.dart';

typedef SyncHttpClientFactory = http.Client Function();

final syncHttpClientFactoryProvider = Provider<SyncHttpClientFactory>(
  (_) => http.Client.new,
);

class SyncState {
  const SyncState({
    this.isSyncing = false,
    this.lastSyncedLabel = 'Chưa đồng bộ',
    this.errorMessage,
  });

  final bool isSyncing;
  final String lastSyncedLabel;
  final String? errorMessage;

  SyncState copyWith({
    bool? isSyncing,
    String? lastSyncedLabel,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedLabel: lastSyncedLabel ?? this.lastSyncedLabel,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SyncController extends Notifier<SyncState> {
  static const _automaticRetryDelay = Duration(seconds: 30);

  int _generation = 0;
  String? _activeOwner;
  Future<bool>? _activeRun;
  bool _syncAgain = false;
  Timer? _retryTimer;

  @override
  SyncState build() {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      final previousOwner = previous?.isAuthenticated == true
          ? previous!.userId.toLowerCase()
          : null;
      final nextOwner = next.isAuthenticated ? next.userId.toLowerCase() : null;
      if (previousOwner == nextOwner) return;
      _generation++;
      state = const SyncState();
      if (next.isAuthenticated && _isOnline) {
        syncNow();
      }
    });
    ref.listen<AsyncValue<bool>>(isOnlineProvider, (prev, next) {
      final wasOnline = prev?.value ?? false;
      final isOnline = next.value ?? false;
      if (!wasOnline &&
          isOnline &&
          ref.read(authControllerProvider).isAuthenticated) {
        syncNow();
      }
    });
    ref.listen<VocabularyState>(vocabularyControllerProvider, (previous, next) {
      if (next.pendingSyncCount > 0 &&
          next.pendingSyncCount != previous?.pendingSyncCount &&
          ref.read(authControllerProvider).isAuthenticated &&
          _isOnline) {
        syncNow();
      }
    });
    ref.onDispose(() => _retryTimer?.cancel());
    return const SyncState();
  }

  bool get _isOnline => ref.read(isOnlineProvider).value ?? false;

  Future<bool> syncNow() {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        errorMessage: 'Đăng nhập tài khoản để đồng bộ lên đám mây.',
      );
      return Future.value(false);
    }

    final owner = auth.userId.toLowerCase();
    final activeRun = _activeRun;
    if (activeRun != null) {
      if (_activeOwner == owner) {
        _syncAgain = true;
        return activeRun;
      }
      state = state.copyWith(
        errorMessage:
            'Đồng bộ của tài khoản trước vẫn đang kết thúc. Hãy thử lại sau.',
      );
      return Future.value(false);
    }

    final generation = _generation;
    _activeOwner = owner;
    _syncAgain = false;
    _retryTimer?.cancel();
    _retryTimer = null;
    late final Future<bool> run;
    run = _performSync(generation, owner).whenComplete(() {
      if (identical(_activeRun, run)) {
        _activeRun = null;
        _activeOwner = null;
        final runAgain = _syncAgain;
        _syncAgain = false;
        if (runAgain &&
            ref.read(authControllerProvider).isAuthenticated &&
            _isOnline) {
          unawaited(
            Future<void>.microtask(() async {
              await syncNow();
            }),
          );
        }
      }
    });
    _activeRun = run;
    return run;
  }

  Future<bool> _performSync(int generation, String owner) async {
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final db = await ref.read(learningDatabaseProvider.future);
      if (!_isCurrent(generation, owner)) return false;
      if (db.owner.toLowerCase() != owner) {
        throw StateError('Sync database owner does not match the session');
      }
      final client = ref.read(syncHttpClientFactoryProvider)();
      late final SyncStatus result;
      try {
        final api = SyncApiClient(
          baseUri: ApiConfig.baseUri,
          owner: db.owner,
          allowDevelopmentHttp: ApiConfig.isLocalDevelopment,
          client: client,
          session: () =>
              ref.read(authControllerProvider.notifier).getValidAccessSession(),
        );
        final session = OfflineLearningSession(database: db, api: api);
        try {
          result = await session.worker.run();
        } finally {
          api.close();
        }
      } finally {
        client.close();
      }
      if (!_isCurrent(generation, owner)) return false;
      await ref.read(vocabularyControllerProvider.notifier).load();
      if (!_isCurrent(generation, owner)) return false;

      if (result != SyncStatus.synced) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: _messageFor(result),
        );
        if (result == SyncStatus.deferred) _scheduleRetry();
        return false;
      }

      _retryTimer?.cancel();
      _retryTimer = null;
      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      state = state.copyWith(
        isSyncing: false,
        lastSyncedLabel: 'Hôm nay · $hh:$mm',
      );
      return true;
    } on SyncFailure catch (error) {
      if (!_isCurrent(generation, owner)) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: _messageForFailure(error),
      );
      if (error.retryable) _scheduleRetry();
      return false;
    } on FormatException {
      if (!_isCurrent(generation, owner)) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Máy chủ trả về dữ liệu đồng bộ không hợp lệ.',
      );
      return false;
    } on StateError {
      if (!_isCurrent(generation, owner)) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Không thể dùng dữ liệu tài khoản hiện tại để đồng bộ.',
      );
      return false;
    } on ArgumentError {
      if (!_isCurrent(generation, owner)) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Cấu hình máy chủ đồng bộ không hợp lệ.',
      );
      return false;
    } on Exception {
      if (!_isCurrent(generation, owner)) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage:
            'Đồng bộ thất bại do lỗi hệ thống. Dữ liệu vẫn được giữ lại.',
      );
      return false;
    }
  }

  bool _isCurrent(int generation, String owner) {
    final auth = ref.read(authControllerProvider);
    return generation == _generation &&
        auth.isAuthenticated &&
        auth.userId.toLowerCase() == owner;
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    if (!_isOnline || !ref.read(authControllerProvider).isAuthenticated) {
      _retryTimer = null;
      return;
    }
    _retryTimer = Timer(_automaticRetryDelay, () {
      if (_isOnline && ref.read(authControllerProvider).isAuthenticated) {
        syncNow();
      }
    });
  }

  String _messageFor(SyncStatus status) => switch (status) {
    SyncStatus.synced => '',
    SyncStatus.busy => 'Một tiến trình khác đang đồng bộ. Hãy thử lại sau.',
    SyncStatus.deferred => 'Đồng bộ đang chờ mạng hoặc thời gian thử lại. Thay đổi vẫn nằm an toàn trên thiết bị.',
    SyncStatus.blocked => 'Một thay đổi không hợp lệ đang chặn hàng đợi. Dữ liệu cục bộ được giữ nguyên.',
    SyncStatus.authRequired => 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn. Hãy đăng nhập lại để đồng bộ.',
    SyncStatus.protocolError =>
      'Phản hồi đồng bộ không hợp lệ. Dữ liệu cục bộ vẫn được giữ nguyên.',
    SyncStatus.stopped =>
      'Đồng bộ đã bị dừng; dữ liệu cục bộ vẫn được giữ nguyên.',
    SyncStatus.idle => 'Đồng bộ chưa được thực hiện.',
  };

  String _messageForFailure(SyncFailure failure) {
    if (failure.status == 401 || failure.status == 403) {
      return _messageFor(SyncStatus.authRequired);
    }
    return 'Đồng bộ thất bại (${failure.code}). Dữ liệu cục bộ vẫn được giữ nguyên.';
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);
