import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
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
  });

  final String? cardId;
  final String? initialWord;
  final String? initialMeaning;
  final String? initialPhonetic;
  final String? initialExample;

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
    final wordErr = AppValidators.requiredField(_wordController.text, 'Từ vựng');
    final meaningErr =
        AppValidators.requiredField(_meaningController.text, 'Nghĩa');
    setState(() {
      _wordError = wordErr;
      _meaningError = meaningErr;
    });
    if (wordErr != null || meaningErr != null) return;

    setState(() => _isSaving = true);
    try {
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
        await ctrl.createCard(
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
          content: Text(
            _isEdit ? 'Đã cập nhật thẻ từ!' : 'Đã lưu thẻ từ mới!',
          ),
        ),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể lưu thẻ từ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
                  label: 'Lưu thẻ từ',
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

