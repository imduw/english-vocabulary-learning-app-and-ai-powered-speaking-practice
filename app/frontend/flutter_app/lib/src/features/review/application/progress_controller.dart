import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/network/api_config.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../data/local/app_database.dart';
import '../../../data/progress/progress_api_client.dart';
import '../../../data/progress/progress_repository.dart';
import '../../../data/progress/progress_sync_worker.dart';
import '../../../data/sync/sync_api_client.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_api_client.dart';
import '../../profile/application/sync_controller.dart';
import '../../vocabulary/application/vocabulary_controller.dart';

typedef ProgressHttpClientFactory = http.Client Function();

final progressHttpClientFactoryProvider = Provider<ProgressHttpClientFactory>(
  (_) => http.Client.new,
);

class ProgressState {
  const ProgressState({
    this.summary,
    this.history = const [],
    this.pendingReviewCount = 0,
    this.localStreak = 0,
    this.isLoading = false,
    this.isSyncing = false,
    this.errorMessage,
    this.notice,
  });

  final Json? summary;
  final List<Json> history;
  final int pendingReviewCount;
  final int localStreak;
  final bool isLoading;
  final bool isSyncing;
  final String? errorMessage;
  final String? notice;

  int get currentStreak {
    final serverStreak = summary?['current_streak'];
    if (pendingReviewCount > 0) return localStreak;
    return serverStreak is int ? serverStreak : localStreak;
  }

  ProgressState copyWith({
    Json? summary,
    bool clearSummary = false,
    List<Json>? history,
    int? pendingReviewCount,
    int? localStreak,
    bool? isLoading,
    bool? isSyncing,
    String? errorMessage,
    bool clearError = false,
    String? notice,
    bool clearNotice = false,
  }) => ProgressState(
    summary: clearSummary ? null : (summary ?? this.summary),
    history: history ?? this.history,
    pendingReviewCount: pendingReviewCount ?? this.pendingReviewCount,
    localStreak: localStreak ?? this.localStreak,
    isLoading: isLoading ?? this.isLoading,
    isSyncing: isSyncing ?? this.isSyncing,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    notice: clearNotice ? null : (notice ?? this.notice),
  );
}

class ProgressController extends Notifier<ProgressState> {
  int _generation = 0;
  String? _owner;
  String? _activeOwner;
  Future<bool>? _activeRun;

  @override
  ProgressState build() {
    _owner = localOwnerIdForAuth(ref.read(authControllerProvider));
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      final nextOwner = localOwnerIdForAuth(next);
      if (nextOwner == _owner) return;
      _owner = nextOwner;
      _generation++;
      state = const ProgressState(isLoading: true);
      Future<void>.microtask(load);
    });
    ref.listen<AsyncValue<bool>>(isOnlineProvider, (previous, next) {
      if (!(previous?.value ?? false) &&
          (next.value ?? false) &&
          ref.read(authControllerProvider).isAuthenticated) {
        syncNow();
      }
    });
    Future<void>.microtask(load);
    return const ProgressState(isLoading: true);
  }

  Future<void> load({bool sync = true}) async {
    if (!ref.mounted) return;
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final db = await ref.read(learningDatabaseProvider.future);
      if (!_isOwnerCurrent(generation, owner) ||
          db.owner.toLowerCase() != owner?.toLowerCase()) {
        return;
      }
      final repository = ProgressRepository(db);
      final summary = await repository.cachedSummary();
      final cachedHistory = await repository.cachedHistory();
      final history = cachedHistory.isEmpty
          ? await repository.recentEvents()
          : cachedHistory;
      final pending = await repository.pendingCount();
      final localStreak = await repository.localCurrentStreak();
      if (!_isOwnerCurrent(generation, owner)) return;
      state = state.copyWith(
        summary: summary,
        clearSummary: summary == null,
        history: history,
        pendingReviewCount: pending,
        localStreak: localStreak,
        isLoading: false,
        clearError: true,
      );
      final auth = ref.read(authControllerProvider);
      if (sync &&
          auth.isAuthenticated &&
          (ref.read(isOnlineProvider).value ?? false)) {
        await syncNow();
      }
    } on DatabaseException {
      if (_isOwnerCurrent(generation, owner)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Không thể đọc lịch sử ôn tập trên thiết bị.',
        );
      }
    } on StateError {
      if (_isOwnerCurrent(generation, owner)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Cơ sở dữ liệu tiến độ không khớp tài khoản hiện tại.',
        );
      }
    } on FormatException {
      if (_isOwnerCurrent(generation, owner)) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Dữ liệu tiến độ lưu trên thiết bị không hợp lệ.',
        );
      }
    }
  }

  Future<void> refreshLocal() => load(sync: false);

  Future<bool> syncNow({bool force = false}) {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        notice: 'Guest: lượt ôn được lưu trên thiết bị, chưa tải lên đám mây.',
        clearError: true,
      );
      return Future.value(false);
    }
    if (!(ref.read(isOnlineProvider).value ?? false)) {
      state = state.copyWith(
        notice: 'Ngoại tuyến: lượt ôn vẫn được giữ trên thiết bị.',
        clearError: true,
      );
      return Future.value(false);
    }

    final owner = auth.userId.toLowerCase();
    final activeRun = _activeRun;
    if (activeRun != null) {
      if (_activeOwner == owner) return activeRun;
      state = state.copyWith(
        notice:
            'Tiến độ của tài khoản trước đang được đồng bộ; hãy thử lại sau.',
      );
      return Future.value(false);
    }
    final generation = _generation;
    late final Future<bool> run;
    run = _performSync(generation, owner, force).whenComplete(() {
      if (identical(_activeRun, run)) {
        _activeRun = null;
        _activeOwner = null;
      }
    });
    _activeOwner = owner;
    _activeRun = run;
    return run;
  }

  Future<bool> _performSync(int generation, String owner, bool force) async {
    state = state.copyWith(
      isSyncing: true,
      clearError: true,
      clearNotice: true,
    );
    final httpClient = ref.read(progressHttpClientFactoryProvider)();
    ProgressApiClient? api;
    try {
      final db = await ref.read(learningDatabaseProvider.future);
      if (!_isCurrent(generation, owner)) return false;
      if (db.owner.toLowerCase() != owner) {
        throw StateError('Progress database owner mismatch');
      }
      final repository = ProgressRepository(db);
      if (force) await repository.retryNow();
      final vocabularySynced = await ref
          .read(syncControllerProvider.notifier)
          .syncNow();
      if (!_isCurrent(generation, owner)) return false;
      if (!vocabularySynced) {
        state = state.copyWith(
          isSyncing: false,
          pendingReviewCount: await repository.pendingCount(),
          notice: 'Đang chờ đồng bộ thẻ từ vựng; lượt ôn vẫn được giữ trên thiết bị.',
        );
        return false;
      }
      api = ProgressApiClient(
        baseUri: ApiConfig.baseUri,
        owner: owner,
        allowDevelopmentHttp: ApiConfig.isLocalDevelopment,
        client: httpClient,
        session: () async {
          final session = await ref
              .read(authControllerProvider.notifier)
              .getValidAccessSession();
          return session;
        },
      );
      final worker = ProgressSyncWorker(
        repository: repository,
        api: api,
        isCurrent: () => _isCurrent(generation, owner),
      );
      final result = await worker.run();
      if (!_isCurrent(generation, owner)) return false;
      final summary = await repository.cachedSummary();
      final cachedHistory = await repository.cachedHistory();
      final history = cachedHistory.isEmpty
          ? await repository.recentEvents()
          : cachedHistory;
      final pending = await repository.pendingCount();
      switch (result) {
        case ProgressSyncResult.synced:
          state = state.copyWith(
            summary: summary,
            clearSummary: summary == null,
            history: history,
            pendingReviewCount: pending,
            isSyncing: false,
            notice: 'Tiến độ ôn tập đã đồng bộ.',
          );
          return true;
        case ProgressSyncResult.deferred:
          state = state.copyWith(
            summary: summary,
            clearSummary: summary == null,
            history: history,
            pendingReviewCount: pending,
            isSyncing: false,
            notice: 'Đang chờ kết nối/thử lại; lượt ôn vẫn được lưu an toàn.',
          );
          return false;
        case ProgressSyncResult.authRequired:
          state = state.copyWith(
            summary: summary,
            history: history,
            pendingReviewCount: pending,
            isSyncing: false,
            errorMessage: 'Phiên đăng nhập hết hạn. Đăng nhập lại để đồng bộ.',
          );
          return false;
        case ProgressSyncResult.blocked:
          state = state.copyWith(
            summary: summary,
            history: history,
            pendingReviewCount: pending,
            isSyncing: false,
            errorMessage: 'Một lượt ôn bị máy chủ từ chối. Dữ liệu được giữ lại để xử lý.',
          );
          return false;
        case ProgressSyncResult.stopped:
          state = state.copyWith(isSyncing: false);
          return false;
      }
    } on SyncFailure catch (error) {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: error.status == 401 || error.status == 403
              ? 'Phiên đăng nhập không hợp lệ. Đăng nhập lại để đồng bộ.'
              : 'Không thể đồng bộ tiến độ (${error.code}); dữ liệu vẫn được giữ lại.',
        );
      }
      return false;
    } on AuthApiException catch (error) {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(isSyncing: false, errorMessage: error.message);
      }
      return false;
    } on FormatException {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: 'Máy chủ trả về dữ liệu tiến độ không hợp lệ.',
        );
      }
      return false;
    } on DatabaseException {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: 'Không thể lưu tiến độ đồng bộ vào thiết bị.',
        );
      }
      return false;
    } on StateError {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage:
              'Không thể dùng dữ liệu tiến độ của tài khoản hiện tại.',
        );
      }
      return false;
    } on ArgumentError {
      if (_isCurrent(generation, owner)) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage: 'Cấu hình máy chủ tiến độ không hợp lệ.',
        );
      }
      return false;
    } finally {
      api?.close();
      httpClient.close();
    }
  }

  bool _isCurrent(int generation, String? owner) {
    final auth = ref.read(authControllerProvider);
    return auth.isAuthenticated &&
        auth.userId.toLowerCase() == owner &&
        _isOwnerCurrent(generation, owner);
  }

  bool _isOwnerCurrent(int generation, String? owner) {
    if (!ref.mounted) return false;
    final auth = ref.read(authControllerProvider);
    return generation == _generation &&
        owner == _owner &&
        localOwnerIdForAuth(auth).toLowerCase() == owner?.toLowerCase();
  }
}

final progressControllerProvider =
    NotifierProvider<ProgressController, ProgressState>(ProgressController.new);
