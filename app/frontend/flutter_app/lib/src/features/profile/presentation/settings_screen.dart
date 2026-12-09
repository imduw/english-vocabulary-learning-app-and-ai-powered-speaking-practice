import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/profile_controller.dart';

/// 17 · Settings Screen (Offline & Cloud Sync + Permissions)
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileControllerProvider);
    final controller = ref.read(profileControllerProvider.notifier);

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
              const LexiSectionTitle(title: 'Ngoại tuyến & đồng bộ'),
              LexiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chế độ ngoại tuyến',
                                style: AppTypography.sectionTitle,
                              ),
                              Text(
                                'Có thể xem từ đã lưu khi không có mạng',
                                style: AppTypography.kicker,
                              ),
                            ],
                          ),
                        ),
                        const LexiTag(
                          label: 'Ready',
                          tone: LexiTagTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const LexiProgressBar(value: 0.72),
                    const SizedBox(height: 6),
                    Text(
                      'Dung lượng lưu trữ cục bộ: 72 MB',
                      style: AppTypography.note,
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Đồng bộ đám mây',
                                style: AppTypography.sectionTitle,
                              ),
                              Text(
                                'Đồng bộ gần nhất: ${profile.lastSyncLabel}',
                                style: AppTypography.kicker,
                              ),
                            ],
                          ),
                        ),
                        const LexiTag(
                          label: 'Đã đồng bộ',
                          tone: LexiTagTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LexiButton(
                      label: 'Đồng bộ ngay',
                      icon: Icons.sync_rounded,
                      variant: LexiButtonVariant.soft,
                      fullWidth: true,
                      isLoading: profile.isSyncing,
                      onPressed: () async {
                        await controller.syncNow();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã hoàn tất đồng bộ đám mây.'),
                            ),
                          );
                        }
                      },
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
                      status: 'Khi sử dụng ứng dụng',
                      tone: LexiTagTone.success,
                    ),
                    SizedBox(height: 12),
                    _PermissionRow(
                      label: 'Micrô',
                      status: 'Khi sử dụng ứng dụng',
                      tone: LexiTagTone.success,
                    ),
                    SizedBox(height: 12),
                    _PermissionRow(
                      label: 'Thông báo',
                      status: 'Không bắt buộc',
                      tone: LexiTagTone.warning,
                    ),
                  ],
                ),
              ),
              Text(
                'Offline: xem và ôn từ đã lưu. Luyện hội thoại với AI và đồng bộ đám mây cần kết nối Internet.',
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
  const _PermissionRow({
    required this.label,
    required this.status,
    required this.tone,
  });

  final String label;
  final String status;
  final LexiTagTone tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.sectionTitle),
        LexiTag(label: status, tone: tone),
      ],
    );
  }
}

