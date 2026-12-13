import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../ai/data/ai_api_client.dart';
import '../../auth/application/auth_controller.dart';
import '../application/roleplay_controller.dart';

class AiRoleplayScreen extends ConsumerStatefulWidget {
  const AiRoleplayScreen({super.key, this.fallbackLocation = AppRoutes.home});

  final String fallbackLocation;

  @override
  ConsumerState<AiRoleplayScreen> createState() => _AiRoleplayScreenState();
}

class _AiRoleplayScreenState extends ConsumerState<AiRoleplayScreen> {
  final _inputController = TextEditingController();
  final _scenarioController = TextEditingController();
  final _scrollController = ScrollController();
  String? _selectedLevel;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(roleplayControllerProvider.notifier).loadRecentSessions(),
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scenarioController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send(RoleplayState state) {
    final controller = ref.read(roleplayControllerProvider.notifier);
    final retrying = state.retryMessageId != null;
    if (retrying) {
      controller.retryMessage();
    } else {
      controller.sendMessage(_inputController.text);
      _inputController.clear();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _confirmDeleteSession(String sessionId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: const Text('Xóa hội thoại?'),
        content: const Text(
          'Toàn bộ nội dung và nhận xét của phiên sẽ bị xóa vĩnh viễn. '
          'Bạn không thể hoàn tác thao tác này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(roleplayControllerProvider.notifier)
        .deleteRecentSession(sessionId);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (previous, next) {
      if (previous?.isAuthenticated != true && next.isAuthenticated) {
        ref.read(roleplayControllerProvider.notifier).loadRecentSessions();
      }
    });
    ref.listen<RoleplayState>(roleplayControllerProvider, (previous, next) {
      if (previous?.isEnding == true && next.session?.status == 'completed') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) context.push(AppRoutes.aiRoleplayResult);
        });
      }
      if (next.session != null &&
          next.session!.messages.length != previous?.session?.messages.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
        });
      }
    });
    final auth = ref.watch(authControllerProvider);
    final state = ref.watch(roleplayControllerProvider);
    final session = state.session;
    final active = session != null && !session.isCompleted;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Luyện hội thoại với AI',
                subtitle: 'Thực hành tình huống thực tế bằng tiếng Anh',
                showBack: true,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(widget.fallbackLocation);
                  }
                },
              ),
              if (!auth.isAuthenticated)
                Expanded(
                  child: Center(
                    child: LexiCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: AppColors.primary,
                            size: 36,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Cần đăng nhập để luyện với AI',
                            style: AppTypography.sectionTitle,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Hội thoại được xử lý và lưu trên máy chủ để bạn nhận xét cuối buổi. Guest vẫn có thể học từ vựng và ôn tập offline.',
                            style: AppTypography.note,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          LexiButton(
                            label: 'Đăng nhập',
                            fullWidth: true,
                            onPressed: () => context.push(AppRoutes.login),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (session == null)
                Expanded(
                  child: state.isLoading && state.recentSessions.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          children: [
                            if (state.errorMessage != null)
                              _ErrorNotice(message: state.errorMessage!),
                            if (state.recentSessionsError != null) ...[
                              _ErrorNotice(message: state.recentSessionsError!),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: state.isLoading
                                      ? null
                                      : () => ref
                                            .read(
                                              roleplayControllerProvider
                                                  .notifier,
                                            )
                                            .loadRecentSessions(),
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text(
                                    'Tải lại hội thoại gần đây',
                                  ),
                                ),
                              ),
                            ],
                            if (state.errorMessage != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => ref
                                      .read(roleplayControllerProvider.notifier)
                                      .loadRecentSessions(),
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Tải lại'),
                                ),
                              ),
                            Text(
                              'Bạn muốn luyện tình huống nào?',
                              style: AppTypography.fieldLabel,
                            ),
                            const SizedBox(height: 6),
                            LexiTextField(
                              controller: _scenarioController,
                              maxLines: 4,
                              enabled: !state.isGeneratingScenario,
                              onChanged: (_) => setState(() {}),
                              hintText: 'Hãy mô tả tình huống bạn muốn thực hành bằng tiếng Việt hoặc tiếng Anh...',
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Ví dụ: gọi điện đặt lịch khám; hỏi đường ở một thành phố mới; trao đổi với đồng nghiệp về deadline.',
                              style: AppTypography.note,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${_scenarioController.text.length}/600',
                                style: AppTypography.note.copyWith(
                                  color: _scenarioController.text.length > 600
                                      ? AppColors.red
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Trình độ (không bắt buộc)',
                              style: AppTypography.fieldLabel,
                            ),
                            const SizedBox(height: 6),
                            Theme(
                              data: Theme.of(context).copyWith(
                                canvasColor: AppColors.surfaceElevated,
                              ),
                              child: DropdownButtonFormField<String?>(
                                initialValue: _selectedLevel,
                                dropdownColor: AppColors.surfaceElevated,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: null,
                                    child: Text('Thông dụng'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'A1',
                                    child: Text('A1 · Mới bắt đầu'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'A2',
                                    child: Text('A2 · Cơ bản'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'B1',
                                    child: Text('B1 · Trung cấp'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'B2',
                                    child: Text('B2 · Trên trung cấp'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'C1',
                                    child: Text('C1 · Nâng cao'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'C2',
                                    child: Text('C2 · Thành thạo'),
                                  ),
                                ],
                                onChanged: (value) =>
                                    setState(() => _selectedLevel = value),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'AI sẽ tạo vai trò và kịch bản từ mô tả của bạn. Hội thoại được lưu trên máy chủ và tự hết hạn sau thời gian không hoạt động.',
                              style: AppTypography.note,
                            ),
                            const SizedBox(height: 16),
                            LexiButton(
                              label: 'Tạo tình huống & bắt đầu',
                              icon: Icons.auto_awesome_rounded,
                              fullWidth: true,
                              isLoading: state.isGeneratingScenario,
                              onPressed:
                                  _scenarioController.text.trim().isEmpty ||
                                      state.isGeneratingScenario ||
                                      _scenarioController.text.trim().length >
                                          600
                                  ? null
                                  : () async {
                                      await ref
                                          .read(
                                            roleplayControllerProvider.notifier,
                                          )
                                          .generateScenario(
                                            description:
                                                _scenarioController.text,
                                            level: _selectedLevel,
                                          );
                                      if (context.mounted &&
                                          ref
                                                  .read(
                                                    roleplayControllerProvider,
                                                  )
                                                  .scenarioDraft !=
                                              null) {
                                        context.push(
                                          AppRoutes.aiRoleplayPreview,
                                        );
                                      }
                                    },
                            ),
                            if (state.recentSessions.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              Text(
                                'Hội thoại gần đây',
                                style: AppTypography.sectionTitle,
                              ),
                              const SizedBox(height: 6),
                              for (final previous in state.recentSessions)
                                Card(
                                  child: ListTile(
                                    title: Text(
                                      previous.persona.replaceAll('_', ' '),
                                    ),
                                    subtitle: Text(
                                      '${previous.level ?? 'Thông dụng'} · ${previous.exchanges} lượt · ${switch (previous.status) {
                                        'completed' => 'Đã kết thúc',
                                        'expired' => 'Đã hết hạn',
                                        _ => 'Đang tiếp tục',
                                      }}',
                                    ),
                                    trailing:
                                        state.deletingSessionId == previous.id
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : IconButton(
                                            tooltip: 'Xóa hội thoại',
                                            onPressed:
                                                state.isLoading ||
                                                    state.deletingSessionId !=
                                                        null
                                                ? null
                                                : () => _confirmDeleteSession(
                                                    previous.id,
                                                  ),
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                            ),
                                          ),
                                    onTap:
                                        state.isLoading ||
                                            state.deletingSessionId != null
                                        ? null
                                        : () => ref
                                              .read(
                                                roleplayControllerProvider
                                                    .notifier,
                                              )
                                              .resume(previous.id),
                                  ),
                                ),
                            ],
                          ],
                        ),
                )
              else ...[
                _SessionHeader(session: session),
                if (session.status == 'expired')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Phiên này đã hết hạn. Bạn có thể xem lại nội dung hoặc bắt đầu phiên mới.',
                      style: AppTypography.note,
                    ),
                  ),
                if (state.errorMessage != null)
                  _ErrorNotice(message: state.errorMessage!),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    itemCount:
                        session.messages.length + (state.isSending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == session.messages.length) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      return _MessageBubble(message: session.messages[index]);
                    },
                  ),
                ),
                if (session.vocabulary.isNotEmpty)
                  _VocabularyPractice(words: session.vocabulary),
                if (state.retryMessageId != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: state.isSending ? null : () => _send(state),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Gửi lại tin nhắn'),
                    ),
                  ),
                if (active) ...[
                  Row(
                    children: [
                      Expanded(
                        child: LexiTextField(
                          controller: _inputController,
                          hintText: 'Nhập câu trả lời bằng tiếng Anh...',
                          onSubmitted: (_) => _send(state),
                        ),
                      ),
                      const SizedBox(width: 8),
                      LexiButton(
                        label: 'Gửi',
                        icon: Icons.send_rounded,
                        onPressed: state.isSending || state.isEnding
                            ? null
                            : () => _send(state),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LexiButton(
                    label: 'Kết thúc và xem nhận xét',
                    variant: LexiButtonVariant.outline,
                    fullWidth: true,
                    isLoading: state.isEnding,
                    onPressed: state.isSending
                        ? null
                        : () => ref
                              .read(roleplayControllerProvider.notifier)
                              .end(),
                  ),
                ] else ...[
                  if (session.status == 'completed' && session.report != null)
                    LexiButton(
                      label: 'Xem nhận xét buổi luyện',
                      icon: Icons.insights_rounded,
                      fullWidth: true,
                      onPressed: () => context.push(AppRoutes.aiRoleplayResult),
                    ),
                  const SizedBox(height: 8),
                  LexiButton(
                    label: 'Bắt đầu phiên mới',
                    fullWidth: true,
                    onPressed: () {
                      ref
                          .read(roleplayControllerProvider.notifier)
                          .resetSession();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Đánh giá chỉ dựa trên nội dung chữ; hệ thống không phân tích phát âm.',
                  style: AppTypography.note,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.session});

  final AiRoleplaySession session;

  @override
  Widget build(BuildContext context) {
    final persona =
        session.scenario?.title ?? session.persona.replaceAll('_', ' ');
    return LexiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const LexiIconBox(icon: Icons.chat_bubble_outline_rounded),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(persona, style: AppTypography.sectionTitle),
                    if (session.scenario != null)
                      Text(
                        '${session.scenario!.aiRole} · ${session.scenario!.learnerRole}',
                        style: AppTypography.note,
                      ),
                    Text(
                      '${session.level ?? 'Thông dụng'} · ${session.exchanges}/${session.maxExchanges} lượt',
                      style: AppTypography.kicker,
                    ),
                  ],
                ),
              ),
              if (session.status == 'active')
                const Icon(Icons.circle, size: 9, color: AppColors.green),
            ],
          ),
          if (session.status == 'active') ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 5,
                value: (session.exchanges / session.maxExchanges).clamp(
                  0.0,
                  1.0,
                ),
                backgroundColor: AppColors.progressTrack,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final AiRoleplayMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          mainAxisAlignment: isUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isUser) ...[
              const CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.primarySoft,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primary,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isUser ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 5),
                    bottomRight: Radius.circular(isUser ? 5 : 18),
                  ),
                  border: isUser ? null : Border.all(color: AppColors.line),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.ink.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.message,
                      style: AppTypography.meaning.copyWith(
                        color: isUser ? Colors.white : AppColors.ink,
                        height: 1.4,
                      ),
                    ),
                    if (message.correction != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isUser
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${message.correction!.original} → ${message.correction!.suggestion}',
                              style: AppTypography.button.copyWith(
                                color: isUser
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              message.correction!.explanation,
                              style: AppTypography.note.copyWith(
                                color: isUser
                                    ? Colors.white
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VocabularyPractice extends StatelessWidget {
  const _VocabularyPractice({required this.words});

  final List<AiRoleplayWord> words;

  @override
  Widget build(BuildContext context) {
    final unused = words.where((word) => word.usedCount == 0).toList();
    if (unused.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LexiCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Thử dùng những từ này', style: AppTypography.button),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final word in unused)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      word.word,
                      style: AppTypography.kicker.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      message,
      style: AppTypography.note.copyWith(color: AppColors.red),
    ),
  );
}
