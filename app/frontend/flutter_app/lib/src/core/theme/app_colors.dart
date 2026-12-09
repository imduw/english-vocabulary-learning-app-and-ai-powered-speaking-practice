import 'package:flutter/material.dart';

/// Color tokens extracted from the Lexi UX/UI Design System.
abstract final class AppColors {
  // Brand & Primary
  static const Color primary = Color(0xFF5267E8);
  static const Color primaryDark = Color(0xFF4054D5);
  static const Color primarySoft = Color(0xFFEEF0FF);
  static const Color primaryBorder = Color(0xFFDFE3FF);
  static const Color flashcardBorder = Color(0xFFE1E5FF);

  static const LinearGradient logoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6478F1), Color(0xFF8B9AFF)],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5369E9), Color(0xFF8292FF)],
  );

  static const LinearGradient flashcardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF0F2FF), Color(0xFFFFFFFF)],
  );

  static const LinearGradient onboardingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE7EAFF), Color(0xFFF7F8FF)],
  );

  // Neutrals & Surfaces
  static const Color background = Color(0xFFF4F6FB);
  static const Color screenBackground = Color(0xFFFBFCFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF182230);
  static const Color textSecondary = Color(0xFF536174);
  static const Color textSubtle = Color(0xFF687589);
  static const Color textMuted = Color(0xFF718096);
  static const Color tabInactive = Color(0xFF9AA5B4);
  static const Color line = Color(0xFFE8EDF3);
  static const Color progressTrack = Color(0xFFEDF0F6);
  static const Color overlayDark = Color(0xFF202938);

  // Semantic Colors
  static const Color mint = Color(0xFFDFF7EE);
  static const Color waveSuccess = Color(0xFFE3F7EF);
  static const Color green = Color(0xFF16865F);

  static const Color orangeSoft = Color(0xFFFFF3DF);
  static const Color orangeText = Color(0xFFB7791F);
  static const Color orange = Color(0xFFF4A340);
  static const Color orangeButton = Color(0xFFE8A13D);

  static const Color redSoft = Color(0xFFFFF0F1);
  static const Color red = Color(0xFFD95B65);
}

