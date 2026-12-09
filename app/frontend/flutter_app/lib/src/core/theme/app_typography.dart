import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Typography tokens matching the Lexi Design System.
abstract final class AppTypography {
  static const TextStyle _base = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: ['Roboto', 'SF Pro Text', 'sans-serif'],
    color: AppColors.ink,
  );

  static TextStyle get brandSplash => _base.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.5,
      );

  static TextStyle get wordDisplay => _base.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      );

  static TextStyle get scoreDisplay => _base.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      );

  static TextStyle get screenTitle => _base.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.2,
      );

  static TextStyle get heroTitle => _base.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        height: 1.25,
        color: Colors.white,
      );

  static TextStyle get statValue => _base.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      );

  static TextStyle get wordTitle => _base.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      );

  static TextStyle get sectionTitle => _base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w800,
      );

  static TextStyle get body => _base.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.5,
      );

  static TextStyle get meaning => _base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: 1.5,
      );

  static TextStyle get button => _base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get kicker => _base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
      );

  static TextStyle get fieldLabel => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      );

  static TextStyle get phonetic => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
      );

  static TextStyle get note => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
        height: 1.6,
      );

  static TextStyle get link => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      );

  static TextStyle get tag => _base.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get bottomTab => _base.copyWith(
        fontSize: 9,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get serifContext => const TextStyle(
        fontFamily: 'Georgia',
        fontFamilyFallback: ['serif'],
        fontSize: 15,
        height: 1.8,
        color: AppColors.ink,
      );
}

