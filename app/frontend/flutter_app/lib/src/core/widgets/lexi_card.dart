import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Standard flat card with a clearly visible border.
class LexiCard extends StatelessWidget {
  const LexiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin = const EdgeInsets.only(bottom: AppSpacing.md),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.of(context).line, width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Gradient Hero Card with decorative top-right circle.
class LexiHeroCard extends StatelessWidget {
  const LexiHeroCard({
    super.key,
    required this.title,
    required this.description,
    required this.action,
  });

  final String title;
  final String description;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -48,
            child: Container(
              width: 145,
              height: 145,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.heroTitle),
                const SizedBox(height: 7),
                Text(
                  description,
                  style: AppTypography.meaning.copyWith(
                    color: const Color(0xFFE8EBFF),
                  ),
                ),
                const SizedBox(height: 14),
                action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 42x42 soft icon container.
class LexiIconBox extends StatelessWidget {
  const LexiIconBox({super.key, this.icon, this.text, this.size = 42});

  final IconData? icon;
  final String? text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.of(context).primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.iconBox),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: 20, color: AppColors.of(context).primary)
          : Text(
              text ?? 'Aa',
              style: AppTypography.sectionTitle.copyWith(
                color: AppColors.of(context).primary,
              ),
            ),
    );
  }
}
