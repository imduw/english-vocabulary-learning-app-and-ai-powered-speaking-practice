import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../vocabulary/application/vocabulary_controller.dart';
import '../application/ocr_controller.dart';
import 'word_detail_sheet.dart';

/// 06 · OCR Result Screen with inline TextArea editing and Bottom Sheet word lookup
class OcrResultScreen extends ConsumerStatefulWidget {
  const OcrResultScreen({super.key});

  @override
  ConsumerState<OcrResultScreen> createState() => _OcrResultScreenState();
}

class _OcrResultScreenState extends ConsumerState<OcrResultScreen> {
  final TextEditingController _editController = TextEditingController();
  bool _editDirty = false;
  bool _isSavingSelected = false;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _editController.dispose();
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _handleBack() async {
    final ocr = ref.read(ocrControllerProvider);
    if (ocr.isEditing && _editDirty) {
      final confirm = await LexiConfirmDialog.show(
        context,
        title: 'Thay đổi chưa được lưu',
        message: 'Bạn đang sửa văn bản OCR. Bạn có chắc muốn thoát không?',
        cancelLabel: 'Ở lại',
        confirmLabel: 'Thoát',
      );
      if (!confirm || !mounted) return;
      ref.read(ocrControllerProvider.notifier).cancelEditing();
    }
    ref.read(ocrControllerProvider.notifier).resetSession();
    if (mounted) context.pop();
  }

  void _startEditing(String currentText) {
    _editController.text = currentText;
    _editDirty = false;
    ref.read(ocrControllerProvider.notifier).startEditing();
  }

  void _cancelEditing() {
    _editDirty = false;
    ref.read(ocrControllerProvider.notifier).cancelEditing();
  }

  void _saveEditing() {
    _editDirty = false;
    ref.read(ocrControllerProvider.notifier).saveEditing(_editController.text);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã cập nhật văn bản nhận diện.')),
    );
  }

  Future<void> _saveSelectedWords(OcrController controller) async {
    if (_isSavingSelected) return;
    final selected = List<String>.from(
      ref.read(ocrControllerProvider).selectedWords,
    );
    if (selected.isEmpty) return;

    setState(() => _isSavingSelected = true);
    try {
      final vocab = ref.read(vocabularyControllerProvider.notifier);
      for (final word in selected) {
        final candidate = controller.lookupWord(word);
        await vocab.createCard(
          word: candidate.word,
          meaning: candidate.viMeaning,
          phonetic: candidate.phonetic == '—' ? '' : candidate.phonetic,
          example: candidate.exampleContext,
        );
      }
      if (!mounted) return;
      controller.clearWordSelection();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            selected.length == 1
                ? 'Đã lưu 1 thẻ từ vào kho.'
                : 'Đã lưu ${selected.length} thẻ từ vào kho.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể lưu các thẻ từ: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSavingSelected = false);
    }
  }

  List<InlineSpan> _buildHighlightedSpans(
    String text,
    OcrController controller,
  ) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final tokens = text.split(RegExp(r'(\s+)'));
    final spans = <InlineSpan>[];

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final clean = token
          .toLowerCase()
          .replaceAll(RegExp(r"[^a-z']"), '')
          .replaceAll(RegExp(r"^'+|'+$"), '');
      if (clean.length >= 2) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            WordDetailBottomSheet.show(
              context,
              candidate: controller.lookupWord(clean),
              onResolved: controller.updateResolvedCandidate,
              onSelected: () {
                final selected = ref.read(ocrControllerProvider).selectedWords;
                if (!selected.contains(clean)) {
                  controller.toggleWordSelection(clean);
                }
              },
            );
          };
        _recognizers.add(recognizer);
        final isSelected = ref
            .read(ocrControllerProvider)
            .selectedWords
            .contains(clean);
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: AppTypography.serifContext.copyWith(
              color: isSelected ? AppColors.of(context).primary : null,
              fontWeight: isSelected ? FontWeight.w700 : null,
              backgroundColor: isSelected
                  ? AppColors.of(context).primarySoft
                  : null,
              decoration: isSelected ? TextDecoration.underline : null,
              decorationColor: isSelected
                  ? AppColors.of(context).primary
                  : null,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: AppTypography.serifContext));
      }
      if (i < tokens.length - 1) {
        spans.add(TextSpan(text: ' ', style: AppTypography.serifContext));
      }
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final ocr = ref.watch(ocrControllerProvider);
    final controller = ref.read(ocrControllerProvider.notifier);

    return PopScope(
      canPop: !(ocr.isEditing && _editDirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LexiAppBar(
                  title: 'Ôn tập text',
                  subtitle: 'Chạm vào từ bạn muốn lưu',
                  showBack: true,
                  onBack: _handleBack,
                ),
                LexiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Văn bản đã nhận diện',
                            style: AppTypography.sectionTitle,
                          ),
                          LexiTag(
                            label: '${ocr.confidencePercent}% confidence',
                            tone: LexiTagTone.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (ocr.isEditing) ...[
                        LexiTextField(
                          controller: _editController,
                          maxLines: 4,
                          onChanged: (_) => _editDirty = true,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: LexiButton(
                                label: 'Hủy',
                                variant: LexiButtonVariant.outline,
                                small: true,
                                onPressed: _cancelEditing,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: LexiButton(
                                label: 'Xong',
                                small: true,
                                onPressed: _saveEditing,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        SelectableText.rich(
                          TextSpan(
                            children: _buildHighlightedSpans(
                              ocr.recognizedText,
                              controller,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Chạm vào bất kỳ từ để xem nghĩa, chọn và lưu flashcard.',
                          style: AppTypography.note,
                        ),
                      ],
                    ],
                  ),
                ),
                LexiSectionTitle(
                  title: 'Từ đã chọn',
                  trailing: LexiTag(
                    label: '${ocr.selectedWords.length} selected',
                    tone: LexiTagTone.info,
                  ),
                ),
                if (ocr.selectedWords.isEmpty)
                  LexiCard(
                    child: Text(
                      'Chạm vào một từ trong văn bản để thêm vào danh sách.',
                      style: AppTypography.note,
                    ),
                  )
                else
                  ...ocr.selectedWords.map((word) {
                    final item = controller.lookupWord(word);
                    return LexiCard(
                      onTap: () => WordDetailBottomSheet.show(
                        context,
                        candidate: item,
                        onResolved: controller.updateResolvedCandidate,
                        onSelected: () {
                          final selected = ref
                              .read(ocrControllerProvider)
                              .selectedWords;
                          if (!selected.contains(word)) {
                            controller.toggleWordSelection(word);
                          }
                        },
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.word,
                                  style: AppTypography.sectionTitle,
                                ),
                                Text(
                                  item.phonetic == '—'
                                      ? item.viMeaning
                                      : '${item.phonetic}  ·  ${item.viMeaning}',
                                  style: AppTypography.kicker,
                                ),
                              ],
                            ),
                          ),
                          LexiFilterChip(
                            label: 'Selected',
                            icon: Icons.check_rounded,
                            selected: true,
                            onTap: () =>
                                controller.toggleWordSelection(item.word),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 6),
                LexiButton(
                  label: 'Lưu các từ đã chọn',
                  icon: Icons.arrow_forward_rounded,
                  fullWidth: true,
                  isLoading: _isSavingSelected,
                  onPressed: ocr.selectedWords.isEmpty || _isSavingSelected
                      ? null
                      : () => _saveSelectedWords(controller),
                ),
                if (!ocr.isEditing) ...[
                  const SizedBox(height: 8),
                  LexiButton(
                    label: 'Chỉnh sửa văn bản',
                    icon: Icons.edit_rounded,
                    variant: LexiButtonVariant.outline,
                    fullWidth: true,
                    onPressed: () => _startEditing(ocr.recognizedText),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
