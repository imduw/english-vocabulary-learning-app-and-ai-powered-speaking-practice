import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/app_database.dart';
import '../../ai/application/ai_providers.dart';
import '../../ai/data/ai_api_client.dart';
import '../../auth/application/auth_controller.dart';

class RoleplayState {
  const RoleplayState({
    this.recentSessions = const [],
    this.scenarioDraft,
    this.scenarioDescription,
    this.scenarioLevel,
    this.session,
    this.isLoading = false,
    this.isGeneratingScenario = false,
    this.isSending = false,
    this.isEnding = false,
    this.deletingSessionId,
    this.errorMessage,
    this.recentSessionsError,
    this.retryMessage,
    this.retryMessageId,
  });

  final List<AiRoleplaySessionSummary> recentSessions;
  final AiRoleplayScenario? scenarioDraft;
  final String? scenarioDescription;
  final String? scenarioLevel;
  final AiRoleplaySession? session;
  final bool isLoading;
  final bool isGeneratingScenario;
  final bool isSending;
  final bool isEnding;
  final String? deletingSessionId;
  final String? errorMessage;
  final String? recentSessionsError;
  final String? retryMessage;
  final String? retryMessageId;

  RoleplayState copyWith({
    List<AiRoleplaySessionSummary>? recentSessions,
    AiRoleplayScenario? scenarioDraft,
    String? scenarioDescription,
    String? scenarioLevel,
    bool clearScenarioDraft = false,
    AiRoleplaySession? session,
    bool clearSession = false,
    bool? isLoading,
    bool? isGeneratingScenario,
    bool? isSending,
    bool? isEnding,
    String? deletingSessionId,
    bool clearDeletingSessionId = false,
    String? errorMessage,
    bool clearError = false,
    String? recentSessionsError,
    bool clearRecentSessionsError = false,
    String? retryMessage,
    String? retryMessageId,
    bool clearRetry = false,
  }) => RoleplayState(
    recentSessions: recentSessions ?? this.recentSessions,
    scenarioDraft:
        scenarioDraft ?? (clearScenarioDraft ? null : this.scenarioDraft),
    scenarioDescription:
        scenarioDescription ??
        (clearScenarioDraft ? null : this.scenarioDescription),
    scenarioLevel:
        scenarioLevel ?? (clearScenarioDraft ? null : this.scenarioLevel),
    session: clearSession ? null : (session ?? this.session),
    isLoading: isLoading ?? this.isLoading,
    isGeneratingScenario: isGeneratingScenario ?? this.isGeneratingScenario,
    isSending: isSending ?? this.isSending,
    isEnding: isEnding ?? this.isEnding,
    deletingSessionId: clearDeletingSessionId
        ? null
        : (deletingSessionId ?? this.deletingSessionId),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    recentSessionsError: clearRecentSessionsError
        ? null
        : (recentSessionsError ?? this.recentSessionsError),
    retryMessage: clearRetry ? null : (retryMessage ?? this.retryMessage),
    retryMessageId: clearRetry ? null : (retryMessageId ?? this.retryMessageId),
  );
}

class RoleplayController extends Notifier<RoleplayState> {
  String? _owner;
  int _generation = 0;

  @override
  RoleplayState build() {
    final auth = ref.read(authControllerProvider);
    _owner = auth.isAuthenticated ? auth.userId.toLowerCase() : null;
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      final nextOwner = next.isAuthenticated ? next.userId.toLowerCase() : null;
      if (_owner == nextOwner) return;
      _owner = nextOwner;
      _generation++;
      state = const RoleplayState();
    });
    return const RoleplayState();
  }

  Future<void> loadRecentSessions() async {
    if (!_authenticated) {
      state = state.copyWith(
        errorMessage: 'Đăng nhập để bắt đầu luyện hội thoại với AI.',
      );
      return;
    }
    if (state.isLoading) return;
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final recentSessions = await ref
          .read(aiApiClientProvider)
          .listRoleplays();
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        recentSessions: recentSessions,
        isLoading: false,
        clearError: true,
        clearRecentSessionsError: true,
      );
    } on AiApiException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        recentSessionsError: 'Không tải được hội thoại gần đây. Bạn vẫn có thể tạo tình huống mới.',
      );
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        recentSessionsError: 'Danh sách hội thoại không hợp lệ. Bạn vẫn có thể tạo tình huống mới.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        recentSessionsError: 'Không thể tải hội thoại do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  Future<void> generateScenario({
    required String description,
    String? level,
  }) async {
    final trimmed = description.trim();
    if (trimmed.isEmpty || trimmed.length > 600) {
      state = state.copyWith(
        errorMessage: 'Mô tả tình huống cần có từ 1 đến 600 ký tự.',
      );
      return;
    }
    if (state.isGeneratingScenario) return;
    if (!_authenticated) {
      state = state.copyWith(
        errorMessage: 'Đăng nhập để tạo tình huống luyện hội thoại với AI.',
      );
      return;
    }
    final generation = _generation;
    final owner = _owner;
    final preserveDraft =
        state.scenarioDescription == trimmed &&
        state.scenarioLevel == level &&
        state.scenarioDraft != null;
    state = state.copyWith(
      isGeneratingScenario: true,
      scenarioDescription: trimmed,
      scenarioLevel: level,
      clearScenarioDraft: !preserveDraft,
      clearError: true,
    );
    try {
      final scenario = await ref
          .read(aiApiClientProvider)
          .generateRoleplayScenario(description: trimmed, level: level);
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        scenarioDraft: scenario,
        isGeneratingScenario: false,
        clearError: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isGeneratingScenario: false,
        errorMessage: error.message,
      );
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isGeneratingScenario: false,
        errorMessage: 'AI trả về kịch bản không hợp lệ. Hãy tạo lại.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isGeneratingScenario: false,
        errorMessage: 'Không thể tạo tình huống do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  Future<void> resume(String sessionId) async {
    if (!_authenticated) return;
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await ref
          .read(aiApiClientProvider)
          .getRoleplay(sessionId);
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        session: session,
        recentSessions: _upsertSummary(session),
        isLoading: false,
        clearError: true,
        clearRetry: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Máy chủ trả về hội thoại không hợp lệ.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể mở hội thoại do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  Future<void> deleteRecentSession(String sessionId) async {
    if (!_authenticated || state.isLoading || state.deletingSessionId != null) {
      return;
    }
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(deletingSessionId: sessionId, clearError: true);
    try {
      await ref.read(aiApiClientProvider).deleteRoleplay(sessionId);
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        recentSessions: state.recentSessions
            .where((session) => session.id != sessionId)
            .toList(growable: false),
        clearDeletingSessionId: true,
        clearError: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        clearDeletingSessionId: true,
        errorMessage: error.message,
      );
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        clearDeletingSessionId: true,
        errorMessage:
            'Máy chủ chưa xác nhận xóa hội thoại. Hãy tải lại danh sách.',
      );
    }
  }

  Future<void> start({
    String? persona,
    String? description,
    AiRoleplayScenario? scenario,
    String? level,
  }) async {
    if (state.isLoading || state.isGeneratingScenario) return;
    if (!_authenticated) {
      state = state.copyWith(
        errorMessage: 'Đăng nhập để bắt đầu luyện hội thoại với AI.',
      );
      return;
    }
    final selectedScenario = scenario ?? state.scenarioDraft;
    final selectedDescription = description ?? state.scenarioDescription;
    if (persona == null &&
        (selectedScenario == null ||
            selectedDescription?.trim().isNotEmpty != true)) {
      state = state.copyWith(
        errorMessage: 'Hãy tạo và xem trước tình huống trước khi bắt đầu.',
      );
      return;
    }
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(isLoading: true, clearError: true, clearRetry: true);
    try {
      final session = await ref
          .read(aiApiClientProvider)
          .createRoleplay(
            persona: persona,
            description: selectedDescription,
            scenario: selectedScenario,
            level: level ?? state.scenarioLevel,
          );
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        session: session,
        recentSessions: _upsertSummary(session),
        isLoading: false,
        clearScenarioDraft: true,
        clearError: true,
        clearRecentSessionsError: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Máy chủ trả về hội thoại không hợp lệ.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể bắt đầu hội thoại do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isSending || state.isLoading) return;
    if (state.retryMessageId != null) {
      state = state.copyWith(
        errorMessage: 'Hãy gửi lại tin nhắn đang chờ trước khi tiếp tục.',
      );
      return;
    }
    final session = state.session;
    if (session == null || session.isCompleted) return;
    await _send(trimmed, newRoleplayMessageId());
  }

  Future<void> retryMessage() async {
    final message = state.retryMessage;
    final id = state.retryMessageId;
    if (message == null || id == null || state.isSending) return;
    await _send(message, id);
  }

  Future<void> _send(String text, String clientMessageId) async {
    final session = state.session;
    if (session == null) return;
    final generation = _generation;
    final owner = _owner;
    final alreadyQueued =
        state.retryMessageId == clientMessageId &&
        session.messages.lastOrNull?.role == 'user' &&
        session.messages.lastOrNull?.message == text;
    state = state.copyWith(
      session: AiRoleplaySession(
        id: session.id,
        persona: session.persona,
        level: session.level,
        status: session.status,
        messages: alreadyQueued
            ? session.messages
            : [
                ...session.messages,
                AiRoleplayMessage(role: 'user', message: text),
              ],
        vocabulary: session.vocabulary,
        exchanges: session.exchanges,
        maxExchanges: session.maxExchanges,
        updatedAt: session.updatedAt,
        report: session.report,
        scenario: session.scenario,
      ),
      isSending: true,
      clearError: true,
      retryMessage: text,
      retryMessageId: clientMessageId,
    );
    try {
      final updated = await ref
          .read(aiApiClientProvider)
          .sendRoleplayMessage(
            sessionId: session.id,
            message: text,
            clientMessageId: clientMessageId,
          );
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        session: updated,
        recentSessions: _upsertSummary(updated),
        isSending: false,
        clearError: true,
        clearRetry: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isSending: false, errorMessage: error.message);
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isSending: false,
        errorMessage: 'Máy chủ trả về lượt hội thoại không hợp lệ.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isSending: false,
        errorMessage: 'Không thể gửi tin nhắn do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  Future<void> end() async {
    final session = state.session;
    if (session == null || session.isCompleted || state.isEnding) return;
    final generation = _generation;
    final owner = _owner;
    state = state.copyWith(isEnding: true, clearError: true);
    try {
      final result = await ref
          .read(aiApiClientProvider)
          .endRoleplay(session.id);
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        session: result,
        recentSessions: _upsertSummary(result),
        isEnding: false,
        clearError: true,
      );
    } on AiApiException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(isEnding: false, errorMessage: error.message);
    } on FormatException {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isEnding: false,
        errorMessage: 'Máy chủ trả về báo cáo không hợp lệ.',
      );
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      state = state.copyWith(
        isEnding: false,
        errorMessage: 'Không thể kết thúc hội thoại do lỗi kết nối. Hãy thử lại.',
      );
    }
  }

  void resetSession() {
    state = state.copyWith(
      clearSession: true,
      clearScenarioDraft: true,
      isSending: false,
      isEnding: false,
      isGeneratingScenario: false,
      clearError: true,
      clearRetry: true,
      isLoading: false,
    );
  }

  bool get _authenticated {
    final auth = ref.read(authControllerProvider);
    return auth.isAuthenticated && auth.userId.toLowerCase() == _owner;
  }

  List<AiRoleplaySessionSummary> _upsertSummary(AiRoleplaySession session) => [
    AiRoleplaySessionSummary(
      id: session.id,
      persona: session.persona,
      level: session.level,
      status: session.status,
      exchanges: session.exchanges,
      updatedAt: session.updatedAt,
      scenario: session.scenario,
    ),
    ...state.recentSessions.where((item) => item.id != session.id),
  ];

  bool _isCurrent(int generation, String? owner) =>
      ref.mounted &&
      generation == _generation &&
      owner == _owner &&
      _authenticated;
}

final roleplayControllerProvider =
    NotifierProvider<RoleplayController, RoleplayState>(RoleplayController.new);

String newRoleplayMessageId() => newId();
