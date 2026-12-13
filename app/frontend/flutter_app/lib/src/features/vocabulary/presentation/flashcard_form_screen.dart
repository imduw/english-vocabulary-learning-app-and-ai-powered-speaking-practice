import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../ai/application/ai_providers.dart';
import '../../ai/data/ai_api_client.dart';
import '../../ocr/application/ocr_controller.dart';
import '../application/vocabulary_controller.dart';

/// 08 · Create / Edit Flashcard Screen
class FlashcardFormScreen extends ConsumerStatefulWidget {
  const FlashcardFormScreen({
    super.key,
    this.cardId,
    this.initialWord,
    this.initialMeaning,
    this.initialPhonetic,
    this.initialExample,
    this.fromOcr = false,
  });

  final String? cardId;
  final String? initialWord;
  final String? initialMeaning;
  final String? initialPhonetic;
  final String? initialExample;
  final bool fromOcr;

  @override
  ConsumerState<FlashcardFormScreen> createState() =>
      _FlashcardFormScreenState();
}

class _FlashcardFormScreenState extends ConsumerState<FlashcardFormScreen> {
  final _wordController = TextEditingController();
  final _meaningController = TextEditingController();
  final _phoneticController = TextEditingController();
  final _exampleController = TextEditingController();

  bool _isDirty = false;
  bool _isSaving = false;
  bool _isGeneratingExample = false;
  String? _wordError;
  String? _meaningError;

  bool get _isEdit => widget.cardId != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.cardId != null
        ? ref.read(vocabularyControllerProvider).findById(widget.cardId!)
        : null;
    _wordController.text = existing?.word ?? widget.initialWord ?? '';
    _meaningController.text = existing?.meaning ?? widget.initialMeaning ?? '';
    _phoneticController.text =
        existing?.phonetic ?? widget.initialPhonetic ?? '';
    _exampleController.text = existing?.example ?? widget.initialExample ?? '';
  }

  @override
  void dispose() {
    _wordController.dispose();
    _meaningController.dispose();
    _phoneticController.dispose();
    _exampleController.dispose();
    super.dispose();
  }

  Future<void> _handleExit() async {
    if (!_isDirty) {
      if (mounted) context.pop();
      return;
    }
    final confirm = await LexiConfirmDialog.show(
      context,
      title: 'Thay đổi chưa được lưu',
      message: 'Bạn có thay đổi chưa lưu. Bạn có chắc muốn thoát không?',
      cancelLabel: 'Ở lại',
      confirmLabel: 'Thoát',
    );
    if (confirm && mounted) {
      context.pop();
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final wordErr = AppValidators.requiredField(
      _wordController.text,
      'Từ vựng',
    );
    final meaningErr = AppValidators.requiredField(
      _meaningController.text,
      'Nghĩa',
    );
    setState(() {
      _wordError = wordErr;
      _meaningError = meaningErr;
    });
    if (wordErr != null || meaningErr != null) return;

    setState(() => _isSaving = true);
    String? createdCardId;
    try {
      if (widget.fromOcr) {
        final ocr = ref.read(ocrControllerProvider.notifier);
        final existing = ocr.lookupWord(_wordController.text.trim());
        ocr.updateResolvedCandidate(
          OcrWordCandidate(
            word: _wordController.text.trim(),
            pos: existing.pos,
            phonetic: _phoneticController.text.trim(),
            viMeaning: _meaningController.text.trim(),
            enDefinition: existing.enDefinition,
            exampleContext: _exampleController.text.trim(),
          ),
        );
        ocr.toggleWordSelection(_wordController.text.trim());
        if (!mounted) return;
        _isDirty = false;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Đã chọn từ để lưu sau')));
        context.pop();
        return;
      }
      final ctrl = ref.read(vocabularyControllerProvider.notifier);
      if (_isEdit) {
        await ctrl.updateCard(
          id: widget.cardId!,
          word: _wordController.text,
          meaning: _meaningController.text,
          phonetic: _phoneticController.text,
          example: _exampleController.text,
        );
      } else {
        createdCardId = await ctrl.createCard(
          word: _wordController.text,
          meaning: _meaningController.text,
          phonetic: _phoneticController.text,
          example: _exampleController.text,
        );
      }
      if (!mounted) return;
      _isDirty = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEdit ? 'Đã cập nhật thẻ từ!' : 'Đã lưu thẻ từ mới!'),
        ),
      );
      final router = GoRouter.of(context);
      router.pop();
      if (!_isEdit && createdCardId != null) {
        router.push('${AppRoutes.flashcardDetail}?id=$createdCardId');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không thể lưu thẻ từ: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _generateExample() async {
    final word = _wordController.text.trim();
    if (word.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhập từ vựng trước khi tạo ví dụ.')),
      );
      return;
    }
    setState(() => _isGeneratingExample = true);
    try {
      final examples = await ref
          .read(aiApiClientProvider)
          .examples(word: word, meaning: _meaningController.text);
      if (!mounted) return;
      final selected = await showModalBottomSheet<AiExample>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            children: [
              Text('Chọn câu ví dụ', style: AppTypography.sectionTitle),
              const SizedBox(height: 8),
              for (final example in examples)
                Card(
                  child: ListTile(
                    title: Text(example.sentence),
                    subtitle: Text(example.translation),
                    trailing: const Icon(Icons.add_circle_outline_rounded),
                    onTap: () => Navigator.pop(context, example),
                  ),
                ),
            ],
          ),
        ),
      );
      if (selected != null && mounted) {
        _exampleController.text = selected.sentence;
        _isDirty = true;
        setState(() {});
      }
    } on AiApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on FormatException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Máy chủ trả về ví dụ không hợp lệ. Hãy thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingExample = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleExit();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LexiAppBar(
                  title: _isEdit ? 'Chỉnh sửa thẻ từ' : 'Thẻ từ mới',
                  subtitle: 'Kiểm tra thông tin trước khi lưu',
                  showBack: true,
                  onBack: _handleExit,
                ),
                LexiTextField(
                  label: 'TỪ VỰNG *',
                  controller: _wordController,
                  hintText: 'Ví dụ: curious',
                  errorText: _wordError,
                  onChanged: (_) {
                    _isDirty = true;
                    if (_wordError != null) setState(() => _wordError = null);
                  },
                ),
                LexiTextField(
                  label: 'NGHĨA *',
                  controller: _meaningController,
                  hintText: 'Ví dụ: tò mò, ham tìm hiểu',
                  errorText: _meaningError,
                  onChanged: (_) {
                    _isDirty = true;
                    if (_meaningError != null) {
                      setState(() => _meaningError = null);
                    }
                  },
                ),
                LexiTextField(
                  label: 'PHIÊN ÂM',
                  controller: _phoneticController,
                  hintText: '/ˈkjʊr.i.əs/',
                  onChanged: (_) => _isDirty = true,
                ),
                LexiTextField(
                  label: 'VÍ DỤ / NGỮ CẢNH',
                  controller: _exampleController,
                  hintText: 'The best way to learn is to stay curious.',
                  maxLines: 3,
                  onChanged: (_) => _isDirty = true,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _isGeneratingExample ? null : _generateExample,
                    icon: _isGeneratingExample
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      _isGeneratingExample
                          ? 'Đang tạo ví dụ...'
                          : 'Tạo ví dụ bằng AI',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 13, bottom: 6),
                  child: Text('NGUỒN', style: AppTypography.fieldLabel),
                ),
                LexiCard(
                  child: Row(
                    children: [
                      const LexiIconBox(icon: Icons.photo_camera_rounded),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kho từ vựng cá nhân',
                              style: AppTypography.sectionTitle,
                            ),
                            Text(
                              'Lưu offline và đồng bộ khi có mạng',
                              style: AppTypography.kicker,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                LexiButton(
                  label: widget.fromOcr ? 'Chọn' : 'Lưu thẻ từ',
                  fullWidth: true,
                  isLoading: _isSaving,
                  onPressed: _save,
                ),
                const SizedBox(height: 8),
                LexiButton(
                  label: 'Hủy',
                  variant: LexiButtonVariant.outline,
                  fullWidth: true,
                  onPressed: _handleExit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
