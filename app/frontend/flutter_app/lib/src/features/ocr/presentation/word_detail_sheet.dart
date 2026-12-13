import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../ai/application/ai_providers.dart';
import '../../ai/data/ai_api_client.dart';
import '../../ai/presentation/ai_explanation_card.dart';
import '../../speaking/application/speaking_controller.dart';
import '../application/ocr_controller.dart';

/// 07 · Word Detail Bottom Sheet (65-80% height, top rounded corners, drag & close)
class WordDetailBottomSheet extends ConsumerStatefulWidget {
  const WordDetailBottomSheet({
    super.key,
    required this.candidate,
    this.onResolved,
    this.onSelected,
  });

  final OcrWordCandidate candidate;
  final ValueChanged<OcrWordCandidate>? onResolved;
  final VoidCallback? onSelected;

  static Future<void> show(
    BuildContext context, {
    required OcrWordCandidate candidate,
    ValueChanged<OcrWordCandidate>? onResolved,
    VoidCallback? onSelected,
  }) {
    return LexiBottomSheet.show<void>(
      context,
      title: 'Chi tiết từ vựng',
      subtitle: 'Ngữ cảnh từ hình ảnh đã quét',
      child: WordDetailBottomSheet(
        candidate: candidate,
        onResolved: onResolved,
        onSelected: onSelected,
      ),
    );
  }

  @override
  ConsumerState<WordDetailBottomSheet> createState() =>
      _WordDetailBottomSheetState();
}

class _WordDetailBottomSheetState extends ConsumerState<WordDetailBottomSheet> {
  bool _isSpeaking = false;
  bool _isLoadingDetails = false;
  OcrWordCandidate? _candidateOverride;

  OcrWordCandidate get _candidate => _candidateOverride ?? widget.candidate;

  String _shortContext(String word, String fullText) {
    final sentences = fullText
        .split(RegExp(r'[.!?\n]+'))
        .map((sentence) => sentence.trim())
        .where((sentence) => sentence.isNotEmpty)
        .toList();
    final match = sentences.cast<String?>().firstWhere(
      (sentence) =>
          sentence!.toLowerCase().contains(RegExp.escape(word.toLowerCase())),
      orElse: () => null,
    );
    final context =
        match ?? (sentences.isNotEmpty ? sentences.first : fullText);
    if (context.length <= 160) return context;
    final index = context.toLowerCase().indexOf(word.toLowerCase());
    if (index < 0) return '${context.substring(0, 160).trim()}...';
    var start = index - 50;
    if (start < 0) start = 0;
    var end = index + word.length + 110;
    if (end > context.length) end = context.length;
    return '${start > 0 ? '...' : ''}${context.substring(start, end).trim()}${end < context.length ? '...' : ''}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCandidateDetails();
    });
  }

  Future<void> _loadCandidateDetails() async {
    if (_isLoadingDetails) return;
    setState(() => _isLoadingDetails = true);
    try {
      final result = await ref
          .read(aiApiClientProvider)
          .explain(word: _candidate.word, language: 'vi');
      if (!mounted) return;
      final entry = result.entries.isNotEmpty ? result.entries.first : null;
      final phonetic = entry?.ipa?.trim();
      final meaning = entry?.translation?.trim();
      final definition = entry?.definition?.trim();
      final pos = entry?.partOfSpeech?.trim();
      String? conciseContext;
      try {
        final examples = await ref
            .read(aiApiClientProvider)
            .examples(word: _candidate.word, meaning: meaning);
        if (examples.isNotEmpty) {
          conciseContext = examples.first.sentence.trim();
        }
      } on AiApiException {
        // Keep a short sentence extracted from the OCR text as fallback.
      } on FormatException {
        // Keep a short sentence extracted from the OCR text as fallback.
      }
      conciseContext ??= _shortContext(
        _candidate.word,
        _candidate.exampleContext,
      );
      setState(() {
        _candidateOverride = OcrWordCandidate(
          word: _candidate.word,
          pos: pos?.isNotEmpty == true ? pos! : _candidate.pos,
          phonetic: phonetic?.isNotEmpty == true
              ? (phonetic!.startsWith('/') ? phonetic : '/$phonetic/')
              : _candidate.phonetic,
          viMeaning: meaning?.isNotEmpty == true
              ? meaning!
              : _candidate.viMeaning,
          enDefinition: definition?.isNotEmpty == true
              ? definition!
              : _candidate.enDefinition,
          exampleContext: conciseContext!,
        );
      });
      widget.onResolved?.call(_candidateOverride!);
    } on AiApiException {
      // Keep the existing dictionary/fallback values if AI is unavailable.
    } on FormatException {
      // Keep the existing dictionary/fallback values if the response is invalid.
    } finally {
      if (mounted) setState(() => _isLoadingDetails = false);
    }
  }

  Future<void> _speak() async {
    if (_isSpeaking) {
      await ref.read(speakingAudioServiceProvider).stopSpeaking();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }

    setState(() => _isSpeaking = true);
    try {
      await ref
          .read(speakingAudioServiceProvider)
          .speak(_candidate.word, language: 'en-US');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể phát âm từ này trên thiết bị.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidate = _candidate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LexiCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            children: [
              LexiTag(label: candidate.pos, tone: LexiTagTone.info),
              const SizedBox(height: 10),
              Text(
                candidate.word,
                style: AppTypography.wordDisplay.copyWith(fontSize: 28),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isLoadingDetails)
                    SizedBox(
                      width: 70,
                      height: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.of(context).primarySoft,
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                      ),
                    )
                  else
                    Text(candidate.phonetic, style: AppTypography.phonetic),
                  const SizedBox(width: 8),
                  LexiFilterChip(
                    label: _isSpeaking ? 'Dừng' : 'Nghe',
                    icon: _isSpeaking
                        ? Icons.stop_rounded
                        : Icons.volume_up_rounded,
                    selected: _isSpeaking,
                    onTap: _speak,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_isLoadingDetails)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(height: 8),
                      SizedBox(
                        width: 180,
                        height: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.of(context).primarySoft,
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Text(
                  candidate.viMeaning,
                  style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  candidate.enDefinition,
                  style: AppTypography.meaning,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        AiExplanationCard(word: candidate.word),
        if (!_isLoadingDetails && candidate.exampleContext.isNotEmpty) ...[
          const LexiSectionTitle(title: 'Ngữ cảnh'),
          LexiCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“${candidate.exampleContext}”',
                  style: AppTypography.serifContext.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: LexiButton(
                label: 'Chỉnh sửa',
                icon: Icons.edit_rounded,
                variant: LexiButtonVariant.outline,
                onPressed: () {
                  final uri = Uri(
                    path: AppRoutes.flashcardForm,
                    queryParameters: {
                      'word': candidate.word,
                      'meaning': candidate.viMeaning,
                      'phonetic': candidate.phonetic,
                      'example': candidate.exampleContext,
                      'fromOcr': 'true',
                    },
                  );
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    router.push(uri.toString());
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LexiButton(
                label: 'Chọn',
                icon: Icons.check_rounded,
                onPressed: () {
                  widget.onSelected?.call();
                  widget.onResolved?.call(candidate);
                  Navigator.of(context).pop();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
