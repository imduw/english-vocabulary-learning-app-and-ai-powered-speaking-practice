import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/vocabulary_controller.dart';

/// 09 · Vocabulary Library Screen
class VocabularyListScreen extends ConsumerStatefulWidget {
  const VocabularyListScreen({super.key});

  @override
  ConsumerState<VocabularyListScreen> createState() =>
      _VocabularyListScreenState();
}

class _VocabularyListScreenState extends ConsumerState<VocabularyListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vocab = ref.watch(vocabularyControllerProvider);
    final controller = ref.read(vocabularyControllerProvider.notifier);
    final filtered = vocab.filteredItems;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.screenTop,
            AppSpacing.screenHorizontal,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Kho từ vựng của tôi',
                subtitle: '${vocab.totalCount} từ trong kho từ vựng',
              ),
              LexiTextField(
                controller: _searchController,
                hintText: 'Tìm kiếm từ vựng...',
                prefixIcon: Icons.search_rounded,
                onChanged: controller.setSearchQuery,
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    LexiFilterChip(
                      label: 'Tất cả ${vocab.totalCount}',
                      selected: vocab.filter == VocabFilter.all,
                      onTap: () => controller.setFilter(VocabFilter.all),
                    ),
                    const SizedBox(width: 7),
                    LexiFilterChip(
                      label: 'Mới ${vocab.newCount}',
                      selected: vocab.filter == VocabFilter.newWord,
                      onTap: () => controller.setFilter(VocabFilter.newWord),
                    ),
                    const SizedBox(width: 7),
                    LexiFilterChip(
                      label: 'Đến hạn ${vocab.dueCount}',
                      selected: vocab.filter == VocabFilter.due,
                      onTap: () => controller.setFilter(VocabFilter.due),
                    ),
                    const SizedBox(width: 7),
                    LexiFilterChip(
                      label: 'Đã học ${vocab.learnedCount}',
                      selected: vocab.filter == VocabFilter.learned,
                      onTap: () => controller.setFilter(VocabFilter.learned),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _buildBody(context, vocab, controller, filtered),
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Thêm từ mới',
                icon: Icons.add_rounded,
                fullWidth: true,
                onPressed: () => context.push(AppRoutes.flashcardForm),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    VocabularyState vocab,
    VocabularyController controller,
    List<VocabCardItem> filtered,
  ) {
    if (vocab.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vocab.errorMessage != null) {
      return Center(
        child: LexiCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(vocab.errorMessage!, style: AppTypography.meaning),
              const SizedBox(height: 12),
              LexiButton(
                label: 'Thử lại',
                small: true,
                onPressed: controller.load,
              ),
            ],
          ),
        ),
      );
    }
    if (filtered.isEmpty) {
      final isLibraryEmpty = vocab.totalCount == 0;
      return SingleChildScrollView(
        child: LexiEmptyState(
          icon: Icons.menu_book_rounded,
          title: isLibraryEmpty
              ? 'Kho từ vựng đang trống'
              : 'Không tìm thấy từ phù hợp',
          description: isLibraryEmpty
              ? 'Hãy chụp một đoạn văn bản tiếng Anh để bắt đầu lưu từ vựng đầu tiên.'
              : 'Thử từ khóa khác hoặc quét thêm từ mới từ thực tế.',
          ctaLabel: 'Quét văn bản ngay',
          ctaIcon: Icons.photo_camera_rounded,
          onCta: () => context.push(AppRoutes.ocrScan),
        ),
      );
    }

    return ListView.builder(
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final item = filtered[index];
        return WordListCard(
          word: item.word,
          phonetic: item.phonetic.isNotEmpty ? item.phonetic : '—',
          meaning: item.meaning,
          statusLabel: item.status,
          tone: item.statusTone,
          onTap: () =>
              context.push('${AppRoutes.flashcardDetail}?id=${item.id}'),
        );
      },
    );
  }
}

