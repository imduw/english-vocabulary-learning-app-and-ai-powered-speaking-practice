import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/ai_providers.dart';
import '../data/ai_api_client.dart';

class AiExplanationCard extends ConsumerStatefulWidget {
  const AiExplanationCard({
    super.key,
    required this.word,
    this.autoLoad = false,
  });

  final String word;
  final bool autoLoad;

  @override
  ConsumerState<AiExplanationCard> createState() => _AiExplanationCardState();
}

class _AiExplanationCardState extends ConsumerState<AiExplanationCard> {
  AiExplanation? _explanation;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(aiApiClientProvider)
          .explain(word: widget.word);
      if (!mounted) return;
      setState(() {
        _explanation = result;
        _loading = false;
      });
    } on AiApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _error = 'Máy chủ trả về phần giải thích không hợp lệ.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LexiButton(
          label: _explanation == null
              ? 'Giải thích từ bằng AI'
              : 'Tải lại giải thích AI',
          icon: Icons.auto_awesome_rounded,
          variant: LexiButtonVariant.outline,
          fullWidth: true,
          isLoading: _loading,
          onPressed: _loading ? null : _load,
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: AppTypography.note.copyWith(
              color: AppColors.of(context).red,
            ),
          ),
        ],
        if (_explanation case final explanation?) ...[
          const SizedBox(height: 10),
          LexiCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Giải thích tiếng Anh · ${explanation.level ?? 'không xác định trình độ'}',
                  style: AppTypography.kicker,
                ),
                if (explanation.source == 'dictionary')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Định nghĩa từ điển dự phòng; không được điều chỉnh theo trình độ.',
                      style: AppTypography.note,
                    ),
                  ),
                if (explanation.entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Chưa tìm thấy mục giải thích.'),
                  ),
                for (final entry in explanation.entries)
                  _ExplanationEntry(entry: entry),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ExplanationEntry extends StatelessWidget {
  const _ExplanationEntry({required this.entry});

  final AiExplanationEntry entry;

  @override
  Widget build(BuildContext context) {
    final title = [
      if (entry.partOfSpeech?.isNotEmpty == true) entry.partOfSpeech!,
      if (entry.cefrLevel?.isNotEmpty == true) entry.cefrLevel!,
      if (entry.ipa?.isNotEmpty == true) entry.ipa!,
    ].join(' · ');
    final collocations = entry.collocations;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Text(
              title,
              style: AppTypography.button.copyWith(
                color: AppColors.of(context).primary,
              ),
            ),
          if (entry.definition?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(entry.definition!, style: AppTypography.meaning),
            ),
          if (entry.translation?.isNotEmpty == true)
            Text(
              'Nghĩa tiếng Việt: ${entry.translation}',
              style: AppTypography.note,
            ),
          if (entry.nuance?.isNotEmpty == true)
            Text('Sắc thái: ${entry.nuance}', style: AppTypography.note),
          if (collocations.isNotEmpty)
            Text(
              'Cụm từ thường gặp: ${collocations.join(', ')}',
              style: AppTypography.note,
            ),
          if (entry.mnemonic?.isNotEmpty == true)
            Text('Mẹo ghi nhớ: ${entry.mnemonic}', style: AppTypography.note),
        ],
      ),
    );
  }
}
