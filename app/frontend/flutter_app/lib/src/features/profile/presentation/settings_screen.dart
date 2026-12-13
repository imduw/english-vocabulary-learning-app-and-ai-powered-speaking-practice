import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../../vocabulary/application/vocabulary_controller.dart';
import '../../review/application/progress_controller.dart';
import '../application/sync_controller.dart';
import '../application/theme_controller.dart';
import 'theme_preference_selector.dart';

/// Settings for local learning data, cloud sync, and feature permissions.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final connection = ref.watch(isOnlineProvider);
    final isOnline = connection.value ?? false;
    final vocabulary = ref.watch(vocabularyControllerProvider);
    final progress = ref.watch(progressControllerProvider);
    final themePreference = ref.watch(themeControllerProvider);
    final pendingCount =
        vocabulary.pendingSyncCount + progress.pendingReviewCount;
    final isSyncing = sync.isSyncing || progress.isSyncing;
    final syncMessage =
        progress.errorMessage ?? sync.errorMessage ?? progress.notice;
    final syncStatus = !auth.isAuthenticated
        ? 'Chỉ lưu trên thiết bị'
        : isSyncing
        ? 'Đang đồng bộ'
        : connection.hasError
        ? 'Không rõ kết nối'
        : connection.isLoading
        ? 'Đang kiểm tra mạng'
        : !isOnline
        ? 'Ngoại tuyến'
        : pendingCount > 0
        ? 'Chờ đồng bộ'
        : sync.lastSyncedLabel == 'Chưa đồng bộ'
        ? 'Sẵn sàng đồng bộ'
        : 'Đã đồng bộ';
    final syncTone = connection.hasError
        ? LexiTagTone.error
        : !auth.isAuthenticated || !isOnline
        ? LexiTagTone.warning
        : isSyncing || pendingCount > 0
        ? LexiTagTone.info
        : LexiTagTone.success;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Cài đặt',
                subtitle: 'Tùy chọn, chế độ ngoại tuyến và đồng bộ',
                showBack: true,
                onBack: () => context.pop(),
              ),
              const LexiSectionTitle(title: 'Giao diện'),
              LexiCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: themePreference.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Không thể tải tùy chọn giao diện.',
                          style: AppTypography.note.copyWith(
                            color: AppColors.of(context).red,
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(themeControllerProvider),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                  data: (selected) => ThemePreferenceSelector(
                    preference: selected,
                    onChanged: (mode) async {
                      try {
                        await ref
                            .read(themeControllerProvider.notifier)
                            .setPreference(mode);
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Không thể lưu tùy chọn giao diện. Hãy thử lại.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ),
              const LexiSectionTitle(title: 'Ngoại tuyến & đồng bộ'),
              LexiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const LexiIconBox(
                          icon: Icons.download_for_offline_rounded,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chế độ ngoại tuyến',
                                style: AppTypography.sectionTitle,
                              ),
                              Text(
                                vocabulary.errorMessage ??
                                    (vocabulary.isLoading
                                        ? 'Đang tải thư viện từ vựng'
                                        : '${vocabulary.totalCount} từ vựng được lưu trên thiết bị'),
                                style: AppTypography.kicker.copyWith(
                                  color: vocabulary.errorMessage != null
                                      ? AppColors.of(context).red
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.of(context).green,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Từ đã lưu có thể xem và ôn tập ngoại tuyến. Dung lượng lưu trữ chưa được đo trong ứng dụng.',
                      style: AppTypography.note,
                    ),
                    const Divider(),
                    Row(
                      children: [
                        const LexiIconBox(icon: Icons.cloud_sync_rounded),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Đồng bộ đám mây',
                                style: AppTypography.sectionTitle,
                              ),
                              Text(
                                'Lần đồng bộ gần nhất: ${sync.lastSyncedLabel}',
                                style: AppTypography.kicker,
                              ),
                            ],
                          ),
                        ),
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: LexiTag(label: syncStatus, tone: syncTone),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      auth.isAuthenticated
                          ? 'Từ vựng và tiến độ ôn tập sẽ được đồng bộ khi có mạng. Thay đổi chưa gửi vẫn được giữ trên thiết bị.'
                          : 'Đăng nhập để đồng bộ từ vựng và tiến độ. Dữ liệu Guest chỉ lưu trên thiết bị.',
                      style: AppTypography.note,
                    ),
                    if (pendingCount > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '$pendingCount thay đổi đang chờ đồng bộ',
                        style: AppTypography.note.copyWith(
                          color: AppColors.of(context).orangeText,
                        ),
                      ),
                    ],
                    if (syncMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        syncMessage,
                        style: AppTypography.note.copyWith(
                          color:
                              progress.errorMessage != null ||
                                  sync.errorMessage != null
                              ? AppColors.of(context).red
                              : AppColors.of(context).textMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    LexiButton(
                      label: auth.isAuthenticated
                          ? 'Đồng bộ ngay'
                          : 'Đăng nhập để đồng bộ',
                      icon: auth.isAuthenticated
                          ? Icons.sync_rounded
                          : Icons.login_rounded,
                      variant: LexiButtonVariant.primary,
                      fullWidth: true,
                      isLoading: isSyncing,
                      onPressed: auth.isAuthenticated
                          ? isOnline
                                ? () => ref
                                      .read(progressControllerProvider.notifier)
                                      .syncNow(force: true)
                                : null
                          : () => context.go(AppRoutes.login),
                    ),
                  ],
                ),
              ),
              const LexiSectionTitle(title: 'Quyền ứng dụng'),
              const LexiCard(
                child: Column(
                  children: [
                    _PermissionRow(
                      label: 'Máy ảnh',
                      status: 'Dùng khi quét OCR',
                    ),
                    SizedBox(height: 12),
                    _PermissionRow(
                      label: 'Micrô',
                      status: 'Dùng khi luyện nói',
                    ),
                    SizedBox(height: 12),
                    _PermissionRow(label: 'Thông báo', status: 'Chưa sử dụng'),
                  ],
                ),
              ),
              Text(
                'Quyền máy ảnh và micrô chỉ được yêu cầu khi bạn mở tính năng tương ứng. Luyện hội thoại AI cần kết nối Internet.',
                style: AppTypography.note,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.label, required this.status});

  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $status',
      child: Row(
        children: [
          Icon(
            label == 'Máy ảnh'
                ? Icons.camera_alt_rounded
                : label == 'Micrô'
                ? Icons.mic_rounded
                : Icons.notifications_none_rounded,
            size: 19,
            color: AppColors.of(context).primary,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: AppTypography.sectionTitle)),
          Text(status, style: AppTypography.kicker),
        ],
      ),
    );
  }
}
