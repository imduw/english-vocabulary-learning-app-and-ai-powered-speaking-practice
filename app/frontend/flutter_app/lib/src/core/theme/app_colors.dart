import 'package:flutter/material.dart';

/// Semantic colors used by Lexi's light and dark Material themes.
abstract final class AppColors {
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

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? AppPalette.dark
          : AppPalette.light);

  static LinearGradient flashcardGradient(BuildContext context) {
    final colors = of(context);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [colors.surfaceElevated, colors.surface],
    );
  }

  static LinearGradient onboardingGradient(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF182620), Color(0xFF0B110F)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE9F7EE), Color(0xFFF8FAFC)],
        );
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.primaryBorder,
    required this.flashcardBorder,
    required this.background,
    required this.screenBackground,
    required this.surface,
    required this.surfaceElevated,
    required this.ink,
    required this.textSecondary,
    required this.textSubtle,
    required this.textMuted,
    required this.tabInactive,
    required this.line,
    required this.progressTrack,
    required this.overlayDark,
    required this.mint,
    required this.waveSuccess,
    required this.green,
    required this.orangeSoft,
    required this.orangeText,
    required this.orange,
    required this.orangeButton,
    required this.redSoft,
    required this.red,
  });

  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color primaryBorder;
  final Color flashcardBorder;
  final Color background;
  final Color screenBackground;
  final Color surface;
  final Color surfaceElevated;
  final Color ink;
  final Color textSecondary;
  final Color textSubtle;
  final Color textMuted;
  final Color tabInactive;
  final Color line;
  final Color progressTrack;
  final Color overlayDark;
  final Color mint;
  final Color waveSuccess;
  final Color green;
  final Color orangeSoft;
  final Color orangeText;
  final Color orange;
  final Color orangeButton;
  final Color redSoft;
  final Color red;

  static const light = AppPalette(
    primary: Color(0xFF15803D),
    primaryDark: Color(0xFF166534),
    primarySoft: Color(0x1F15803D),
    primaryBorder: Color(0x6615803D),
    flashcardBorder: Color(0xFFD8E2DC),
    background: Color(0xFFF1F5F2),
    screenBackground: Color(0xFFF8FAF9),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    ink: Color(0xFF17211B),
    textSecondary: Color(0xFF475569),
    textSubtle: Color(0xFF64748B),
    textMuted: Color(0xFF64748B),
    tabInactive: Color(0xFF64748B),
    line: Color(0xFFD8E2DC),
    progressTrack: Color(0xFFE2E8E4),
    overlayDark: Color(0xFF17211B),
    mint: Color(0x1F059669),
    waveSuccess: Color(0x1F059669),
    green: Color(0xFF047857),
    orangeSoft: Color(0x1FB45309),
    orangeText: Color(0xFF92400E),
    orange: Color(0xFFB45309),
    orangeButton: Color(0xFFB45309),
    redSoft: Color(0x1FB91C1C),
    red: Color(0xFFB91C1C),
  );

  static const dark = AppPalette(
    primary: Color(0xFF22C55E),
    primaryDark: Color(0xFF16A34A),
    primarySoft: Color(0x2622C55E),
    primaryBorder: Color(0x5922C55E),
    flashcardBorder: Color(0xFF40594C),
    background: Color(0xFF121C18),
    screenBackground: Color(0xFF0B110F),
    surface: Color(0xFF121C18),
    surfaceElevated: Color(0xFF1B2922),
    ink: Color(0xFFF3F4F6),
    textSecondary: Color(0xFFB3BDB7),
    textSubtle: Color(0xFF94A39A),
    textMuted: Color(0xFF94A39A),
    tabInactive: Color(0xFF94A39A),
    line: Color(0xFF40594C),
    progressTrack: Color(0xFF182620),
    overlayDark: Color(0xFF1B2922),
    mint: Color(0x2610B981),
    waveSuccess: Color(0x1F10B981),
    green: Color(0xFF10B981),
    orangeSoft: Color(0x26F59E0B),
    orangeText: Color(0xFFF59E0B),
    orange: Color(0xFFF59E0B),
    orangeButton: Color(0xFFD97706),
    redSoft: Color(0x26EF4444),
    red: Color(0xFFEF4444),
  );

  @override
  AppPalette copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primarySoft,
    Color? primaryBorder,
    Color? flashcardBorder,
    Color? background,
    Color? screenBackground,
    Color? surface,
    Color? surfaceElevated,
    Color? ink,
    Color? textSecondary,
    Color? textSubtle,
    Color? textMuted,
    Color? tabInactive,
    Color? line,
    Color? progressTrack,
    Color? overlayDark,
    Color? mint,
    Color? waveSuccess,
    Color? green,
    Color? orangeSoft,
    Color? orangeText,
    Color? orange,
    Color? orangeButton,
    Color? redSoft,
    Color? red,
  }) => AppPalette(
    primary: primary ?? this.primary,
    primaryDark: primaryDark ?? this.primaryDark,
    primarySoft: primarySoft ?? this.primarySoft,
    primaryBorder: primaryBorder ?? this.primaryBorder,
    flashcardBorder: flashcardBorder ?? this.flashcardBorder,
    background: background ?? this.background,
    screenBackground: screenBackground ?? this.screenBackground,
    surface: surface ?? this.surface,
    surfaceElevated: surfaceElevated ?? this.surfaceElevated,
    ink: ink ?? this.ink,
    textSecondary: textSecondary ?? this.textSecondary,
    textSubtle: textSubtle ?? this.textSubtle,
    textMuted: textMuted ?? this.textMuted,
    tabInactive: tabInactive ?? this.tabInactive,
    line: line ?? this.line,
    progressTrack: progressTrack ?? this.progressTrack,
    overlayDark: overlayDark ?? this.overlayDark,
    mint: mint ?? this.mint,
    waveSuccess: waveSuccess ?? this.waveSuccess,
    green: green ?? this.green,
    orangeSoft: orangeSoft ?? this.orangeSoft,
    orangeText: orangeText ?? this.orangeText,
    orange: orange ?? this.orange,
    orangeButton: orangeButton ?? this.orangeButton,
    redSoft: redSoft ?? this.redSoft,
    red: red ?? this.red,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      primaryBorder: Color.lerp(primaryBorder, other.primaryBorder, t)!,
      flashcardBorder: Color.lerp(flashcardBorder, other.flashcardBorder, t)!,
      background: Color.lerp(background, other.background, t)!,
      screenBackground: Color.lerp(
        screenBackground,
        other.screenBackground,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textSubtle: Color.lerp(textSubtle, other.textSubtle, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      tabInactive: Color.lerp(tabInactive, other.tabInactive, t)!,
      line: Color.lerp(line, other.line, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      overlayDark: Color.lerp(overlayDark, other.overlayDark, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      waveSuccess: Color.lerp(waveSuccess, other.waveSuccess, t)!,
      green: Color.lerp(green, other.green, t)!,
      orangeSoft: Color.lerp(orangeSoft, other.orangeSoft, t)!,
      orangeText: Color.lerp(orangeText, other.orangeText, t)!,
      orange: Color.lerp(orange, other.orange, t)!,
      orangeButton: Color.lerp(orangeButton, other.orangeButton, t)!,
      redSoft: Color.lerp(redSoft, other.redSoft, t)!,
      red: Color.lerp(red, other.red, t)!,
    );
  }
}
