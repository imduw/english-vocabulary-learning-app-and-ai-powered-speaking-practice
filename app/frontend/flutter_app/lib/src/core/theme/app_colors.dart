import 'package:flutter/material.dart';

/// Dark Mode Color tokens for the Lexi Design System.
/// Philosophy: Emerald Green × Premium Dark Mode × Modern Gen Z × Gamified Learning
abstract final class AppColors {
  // Brand & Primary Green
  static const Color primary = Color(0xFF22C55E);          // Primary Green #22C55E
  static const Color primaryDark = Color(0xFF16A34A);      // Darker Green for text on light CTA
  static const Color primarySoft = Color(0x2622C55E);      // 15% Green Tint
  static const Color primaryBorder = Color(0x5922C55E);    // 35% Green Border
  static const Color flashcardBorder = Color(0xFF26382F);

  static const LinearGradient logoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF22C55E), Color(0xFF10B981)],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF15803D), Color(0xFF059669)],
  );

  static const LinearGradient flashcardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1B2922), Color(0xFF121C18)],
  );

  static const LinearGradient onboardingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF182620), Color(0xFF0B110F)],
  );

  // Neutrals & Dark Forest Surfaces
  static const Color background = Color(0xFF121C18);       // Dark Input / Surface
  static const Color screenBackground = Color(0xFF0B110F); // #0B110F Dark Forest Obsidian
  static const Color surface = Color(0xFF121C18);          // #121C18 Level 1 Forest Surface
  static const Color surfaceElevated = Color(0xFF1B2922);  // #1B2922 Level 2 Forest Surface
  static const Color ink = Color(0xFFF3F4F6);              // #F3F4F6 Primary Text
  static const Color textSecondary = Color(0xFF9CA3AF);     // #9CA3AF Secondary Text
  static const Color textSubtle = Color(0xFF6B7280);        // Cool Gray
  static const Color textMuted = Color(0xFF64748B);         // Slate Gray
  static const Color tabInactive = Color(0xFF64748B);
  static const Color line = Color(0xFF26382F);              // #26382F Forest Border
  static const Color progressTrack = Color(0xFF182620);
  static const Color overlayDark = Color(0xFF1B2922);

  // Semantic & Gamified Accent Colors
  static const Color mint = Color(0x2610B981);            // 15% Emerald Tint
  static const Color waveSuccess = Color(0x1F10B981);
  static const Color green = Color(0xFF10B981);           // #10B981 Emerald

  static const Color orangeSoft = Color(0x26F59E0B);       // 15% Amber Tint
  static const Color orangeText = Color(0xFFF59E0B);       // #F59E0B Glowing Streak Amber 🔥
  static const Color orange = Color(0xFFF59E0B);
  static const Color orangeButton = Color(0xFFD97706);

  static const Color redSoft = Color(0x26EF4444);          // 15% Crimson Tint
  static const Color red = Color(0xFFEF4444);              // #EF4444 Crimson Error
}
