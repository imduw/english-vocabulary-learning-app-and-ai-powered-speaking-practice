import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum LexiButtonVariant { primary, light, outline, soft, danger }

/// Reusable button supporting all Lexi Design System variants.
class LexiButton extends StatelessWidget {
  const LexiButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = LexiButtonVariant.primary,
    this.icon,
    this.fullWidth = false,
    this.small = false,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final LexiButtonVariant variant;
  final IconData? icon;
  final bool fullWidth;
  final bool small;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (bg, fg, border) = switch (variant) {
      LexiButtonVariant.primary => (
        colors.primary,
        Theme.of(context).colorScheme.onPrimary,
        null,
      ),
      LexiButtonVariant.light => (colors.surface, colors.primaryDark, null),
      LexiButtonVariant.outline => (
        colors.surface,
        colors.ink,
        BorderSide(color: colors.line, width: 1.5),
      ),
      LexiButtonVariant.soft => (colors.primarySoft, colors.primary, null),
      LexiButtonVariant.danger => (
        colors.red,
        Theme.of(context).colorScheme.onError,
        null,
      ),
    };

    final effectiveOnPressed = isLoading ? null : onPressed;
    final minHeight = small ? 36.0 : AppSpacing.minTouchTarget;
    final padding = small
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 15, vertical: 11);

    final child = isLoading
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: small ? 16 : 18, color: fg),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.button.copyWith(
                    color: fg,
                    fontSize: small ? 11 : 12,
                  ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: TextButton(
          onPressed: effectiveOnPressed,
          style: TextButton.styleFrom(
            backgroundColor: effectiveOnPressed == null
                ? bg.withValues(alpha: 0.45)
                : bg,
            foregroundColor: fg,
            padding: padding,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              side: border ?? BorderSide.none,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
