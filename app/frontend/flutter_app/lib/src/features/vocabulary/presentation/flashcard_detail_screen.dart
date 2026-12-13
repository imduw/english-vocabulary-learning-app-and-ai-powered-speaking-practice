import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../ai/presentation/ai_explanation_card.dart';
import '../application/vocabulary_controller.dart';

/// 10 · Flashcard Detail Screen
class FlashcardDetailScreen extends ConsumerWidget {
  const FlashcardDetailScreen({super.key, required this.cardId});

  final String cardId;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await LexiConfirmDialog.show(
      context,
      title: 'Xóa từ vựng?',
      message: 'Bạn có chắc muốn xóa từ này khỏi kho từ vựng? Hành động này không thể hoàn tác.',
      cancelLabel: 'Hủy',
      confirmLabel: 'Xóa',
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(vocabularyControllerProvider.notifier).deleteCard(cardId);
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message == 'Pending review events must sync before deletion'
                  ? 'Hãy đồng bộ lượt ôn đang chờ trước khi xóa thẻ.'
                  : 'Không thể xóa thẻ đang hoạt động.',
            ),
          ),
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã xóa từ vựng.')));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(vocabularyControllerProvider).findById(cardId);

    if (item == null) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              children: [
                LexiAppBar(
                  title: 'Chi tiết từ vựng',
                  showBack: true,
                  onBack: () => context.pop(),
                ),
                const LexiEmptyState(
                  icon: Icons.menu_book_rounded,
                  title: 'Không tìm thấy thẻ từ',
                  description: 'Thẻ từ này có thể đã bị xóa.',
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Chi tiết từ vựng',
                subtitle: item.createdAt.isNotEmpty
                    ? 'Đã lưu: ${item.createdAt.split('T').first}'
                    : null,
                showBack: true,
                onBack: () => context.pop(),
              ),
              LexiCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    LexiTag(
                      label: item.status.toUpperCase(),
                      tone: item.statusTone,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.word,
                      style: AppTypography.wordDisplay,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item.phonetic.isNotEmpty ? item.phonetic : '—',
                          style: AppTypography.phonetic.copyWith(fontSize: 13),
                        ),
                        const SizedBox(width: 8),
                        LexiFilterChip(
                          label: 'Nghe',
                          icon: Icons.volume_up_rounded,
                          selected: false,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Phát âm: ${item.word}')),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      item.meaning,
                      style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              AiExplanationCard(word: item.word),
              const SizedBox(height: 12),
              if (item.example.isNotEmpty) ...[
                const LexiSectionTitle(title: 'Example'),
                LexiCard(
                  child: Text(
                    '“${item.example}”',
                    style: AppTypography.serifContext.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
              const LexiSectionTitle(title: 'Learning history'),
              LexiCard(
                child: Column(
                  children: [
                    _HistoryRow(label: 'Trạng thái', value: item.status),
                    const SizedBox(height: 8),
                    const _HistoryRow(
                      label: 'Lần ôn tiếp theo',
                      value: 'Hôm nay',
                    ),
                    const SizedBox(height: 8),
                    const _HistoryRow(
                      label: 'Chế độ lưu trữ',
                      value: 'Offline',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Chỉnh sửa thẻ từ',
                icon: Icons.edit_rounded,
                fullWidth: true,
                onPressed: () =>
                    context.push('${AppRoutes.flashcardForm}?id=${item.id}'),
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Xóa từ',
                icon: Icons.delete_outline_rounded,
                variant: LexiButtonVariant.outline,
                fullWidth: true,
                onPressed: () => _confirmDelete(context, ref),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Mọi thay đổi được lưu cục bộ và tự động xếp hàng đồng bộ.',
                  style: AppTypography.note.copyWith(
                    color: AppColors.of(context).textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.note),
        Text(value, style: AppTypography.button),
      ],
    );
  }
}
