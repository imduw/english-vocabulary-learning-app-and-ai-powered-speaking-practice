import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Standard Lexi input field supporting Default, Focus, Error, Disabled, and Loading states.
class LexiTextField extends StatelessWidget {
  const LexiTextField({
    super.key,
    this.label,
    this.controller,
    this.hintText,
    this.errorText,
    this.obscureText = false,
    this.enabled = true,
    this.isLoading = false,
    this.maxLines = 1,
    this.prefixIcon,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hintText;
  final String? errorText;
  final bool obscureText;
  final bool enabled;
  final bool isLoading;
  final int maxLines;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      borderSide: BorderSide(color: AppColors.of(context).line, width: 1.5),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 13, bottom: 6),
            child: Text(label!, style: AppTypography.fieldLabel),
          ),
        ],
        TextField(
          controller: controller,
          obscureText: obscureText,
          enabled: enabled,
          maxLines: maxLines,
          keyboardType: keyboardType,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: AppTypography.meaning.copyWith(
            color: enabled
                ? AppColors.of(context).ink
                : AppColors.of(context).tabInactive,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppTypography.kicker,
            errorText: errorText,
            errorStyle: AppTypography.note.copyWith(
              color: AppColors.of(context).red,
            ),
            filled: true,
            fillColor: enabled
                ? AppColors.of(context).surface
                : AppColors.of(context).background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    size: 18,
                    color: AppColors.of(context).textMuted,
                  )
                : null,
            suffixIcon: isLoading
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
            border: border,
            enabledBorder: border,
            disabledBorder: border,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(
                color: AppColors.of(context).primary,
                width: 1.8,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(
                color: AppColors.of(context).red,
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(
                color: AppColors.of(context).red,
                width: 1.8,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
