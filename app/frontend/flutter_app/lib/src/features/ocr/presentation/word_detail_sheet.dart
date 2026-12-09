import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/ocr_controller.dart';

/// 07 · Word Detail Bottom Sheet (65-80% height, top rounded corners, drag & close)
class WordDetailBottomSheet extends StatelessWidget {
  const WordDetailBottomSheet({super.key, required this.candidate});

  final OcrWordCandidate candidate;

  static Future<void> show(
    BuildContext context, {
    required OcrWordCandidate candidate,
  }) {
    return LexiBottomSheet.show<void>(
      context,
      title: 'Chi tiết từ vựng',
      subtitle: 'Ngữ cảnh từ hình ảnh đã quét',
      child: WordDetailBottomSheet(candidate: candidate),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  Text(candidate.phonetic, style: AppTypography.phonetic),
                  const SizedBox(width: 8),
                  LexiFilterChip(
                    label: 'Nghe',
                    icon: Icons.volume_up_rounded,
                    selected: false,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Đang phát âm: ${candidate.word}'),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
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
          ),
        ),
        const LexiSectionTitle(title: 'Ngữ cảnh gốc'),
        LexiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '“${candidate.exampleContext}”',
                style: AppTypography.serifContext.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 6),
              Text(
                'Nguồn: Your scanned image · page 1',
                style: AppTypography.note,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LexiButton(
          label: 'Lưu vào kho từ vựng',
          icon: Icons.add_rounded,
          fullWidth: true,
          onPressed: () {
            final uri = Uri(
              path: AppRoutes.flashcardForm,
              queryParameters: {
                'word': candidate.word,
                'meaning': candidate.viMeaning,
                'phonetic': candidate.phonetic,
                'example': candidate.exampleContext,
              },
            );
            Navigator.of(context).pop();
            context.push(uri.toString());
          },
        ),
      ],
    );
  }
}

