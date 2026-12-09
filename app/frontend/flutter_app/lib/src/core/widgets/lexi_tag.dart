import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum LexiTagTone { success, warning, error, info }

/// Pill status badge matching Lexi semantic colors.
class LexiTag extends StatelessWidget {
  const LexiTag({
    super.key,
    required this.label,
    this.tone = LexiTagTone.success,
  });

  final String label;
  final LexiTagTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      LexiTagTone.success => (AppColors.mint, AppColors.green),
      LexiTagTone.warning => (AppColors.orangeSoft, AppColors.orangeText),
      LexiTagTone.error => (AppColors.redSoft, AppColors.red),
      LexiTagTone.info => (AppColors.primarySoft, AppColors.primary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.tag.copyWith(color: fg),
      ),
    );
  }
}

/// Interactive filter/action chip.
class LexiFilterChip extends StatelessWidget {
  const LexiFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: BorderSide(
          color: selected ? AppColors.primaryBorder : AppColors.line,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? AppColors.primary : AppColors.textSubtle,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: AppTypography.tag.copyWith(
                  color: selected ? AppColors.primary : AppColors.textSubtle,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded linear progress bar (7dp height).
class LexiProgressBar extends StatelessWidget {
  const LexiProgressBar({
    super.key,
    required this.value,
    this.trackColor = AppColors.progressTrack,
    this.fillColor = AppColors.primary,
  });

  final double value;
  final Color trackColor;
  final Color fillColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.progress),
      child: LinearProgressIndicator(
        value: clamped,
        minHeight: 7,
        backgroundColor: trackColor,
        valueColor: AlwaysStoppedAnimation<Color>(fillColor),
      ),
    );
  }
}

