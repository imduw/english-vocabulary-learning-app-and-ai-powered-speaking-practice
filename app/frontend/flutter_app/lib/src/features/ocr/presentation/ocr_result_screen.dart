import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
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

  List<InlineSpan> _buildHighlightedSpans(
    String text,
    OcrController controller,
  ) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    const targets = {'curious', 'opportunity', 'consistent'};
    final tokens = text.split(RegExp(r'(\s+)'));
    final spans = <InlineSpan>[];

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final clean = token.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
      if (targets.contains(clean)) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            WordDetailBottomSheet.show(
              context,
              candidate: controller.lookupWord(clean),
            );
          };
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: AppTypography.serifContext.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w700,
              backgroundColor: const Color(0xFFDFE4FF),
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
    final candidates = controller.candidates;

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
                        Text.rich(
                          TextSpan(
                            children: _buildHighlightedSpans(
                              ocr.recognizedText,
                              controller,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Chạm từ được highlight để xem nghĩa (Bottom Sheet) và lưu flashcard.',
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
                ...candidates.map((item) {
                  final isSel = ocr.selectedWords.contains(item.word);
                  return LexiCard(
                    onTap: () => WordDetailBottomSheet.show(
                      context,
                      candidate: item,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.word, style: AppTypography.sectionTitle),
                              Text(item.viMeaning, style: AppTypography.kicker),
                            ],
                          ),
                        ),
                        LexiFilterChip(
                          label: isSel ? 'Selected' : 'Chọn',
                          icon: Icons.check_rounded,
                          selected: isSel,
                          onTap: () => controller.toggleWordSelection(item.word),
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
                  onPressed: ocr.selectedWords.isEmpty
                      ? null
                      : () {
                          final first = controller.lookupWord(
                            ocr.selectedWords.first,
                          );
                          final uri = Uri(
                            path: AppRoutes.flashcardForm,
                            queryParameters: {
                              'word': first.word,
                              'meaning': first.viMeaning,
                              'phonetic': first.phonetic,
                              'example': first.exampleContext,
                            },
                          );
                          context.push(uri.toString());
                        },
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

