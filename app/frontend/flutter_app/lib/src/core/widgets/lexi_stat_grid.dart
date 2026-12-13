import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'lexi_card.dart';
import 'lexi_tag.dart';

class StatItem {
  const StatItem({required this.value, required this.label});

  final String value;
  final String label;
}

/// 3-column statistics row used in Home, Review Result, and Profile.
class StatGridRow extends StatelessWidget {
  const StatGridRow({super.key, required this.items});

  final List<StatItem> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(items.length, (i) {
        final item = items[i];
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i == items.length - 1 ? 0 : 8),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.of(context).surface,
              borderRadius: BorderRadius.circular(AppRadius.stat),
              border: Border.all(color: AppColors.of(context).line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.value, style: AppTypography.statValue),
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tag.copyWith(
                    color: AppColors.of(context).textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// Vocabulary list item card shared between Home and Vocabulary Library.
class WordListCard extends StatelessWidget {
  const WordListCard({
    super.key,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.statusLabel,
    this.tone = LexiTagTone.success,
    this.onTap,
  });

  final String word;
  final String phonetic;
  final String meaning;
  final String statusLabel;
  final LexiTagTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return LexiCard(
      onTap: onTap,
      child: Row(
        children: [
          const LexiIconBox(text: 'Aa'),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word, style: AppTypography.wordTitle),
                const SizedBox(height: 2),
                Text(phonetic, style: AppTypography.phonetic),
                const SizedBox(height: 2),
                Text(
                  meaning,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meaning,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          LexiTag(label: statusLabel, tone: tone),
        ],
      ),
    );
  }
}
