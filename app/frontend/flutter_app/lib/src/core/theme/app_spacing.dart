import 'package:flutter/widgets.dart';

/// Spacing and border-radius tokens from the Lexi Design System.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const double screenHorizontal = 20;
  static const double screenTop = 16;
  static const double screenBottomWithNav = 84;
  static const double screenBottom = 28;
  static const double minTouchTarget = 44;
  static const double bottomNavHeight = 66;

  static const EdgeInsets screenPadding = EdgeInsets.fromLTRB(
    screenHorizontal,
    screenTop,
    screenHorizontal,
    screenBottom,
  );
}

abstract final class AppRadius {
  static const double xs = 7;
  static const double progress = 9;
  static const double sm = 12;
  static const double iconBox = 13;
  static const double stat = 15;
  static const double md = 16;
  static const double card = 18;
  static const double lg = 20;
  static const double hero = 22;
  static const double flashcard = 23;
  static const double sheet = 24;
  static const double logoSplash = 26;
  static const double pill = 999;
}

