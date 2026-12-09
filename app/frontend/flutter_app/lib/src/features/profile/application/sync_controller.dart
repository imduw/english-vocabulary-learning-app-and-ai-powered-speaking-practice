import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../data/offline_learning_session.dart';
import '../../../data/sync/sync_api_client.dart';
import '../../auth/application/auth_controller.dart';
import '../../vocabulary/application/vocabulary_controller.dart';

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
  @override
  SyncState build() {
    ref.listen<AsyncValue<bool>>(isOnlineProvider, (prev, next) {
      final wasOnline = prev?.value ?? false;
      final isOnline = next.value ?? false;
      if (!wasOnline && isOnline && ref.read(authControllerProvider).isAuthenticated) {
        syncNow();
      }
    });
    return const SyncState();
  }

  Future<bool> syncNow() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) {
      state = state.copyWith(
        errorMessage: 'Đăng nhập tài khoản để đồng bộ lên đám mây.',
      );
      return false;
    }

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final db = await ref.read(learningDatabaseProvider.future);
      final api = SyncApiClient(
        baseUri: ApiConfig.baseUri,
        owner: db.owner,
        allowDevelopmentHttp: ApiConfig.isLocalDevelopment,
        session: () =>
            ref.read(authControllerProvider.notifier).getValidAccessSession(),
      );
      final session = OfflineLearningSession(database: db, api: api);
      await session.worker.run();
      await ref.read(vocabularyControllerProvider.notifier).load();

      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      state = state.copyWith(
        isSyncing: false,
        lastSyncedLabel: 'Hôm nay · $hh:$mm',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Đồng bộ thất bại: $e',
      );
      return false;
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

