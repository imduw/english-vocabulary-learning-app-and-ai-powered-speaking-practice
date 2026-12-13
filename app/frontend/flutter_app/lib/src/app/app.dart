import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../features/profile/application/sync_controller.dart';
import '../features/profile/application/theme_controller.dart';
import '../features/profile/domain/theme_preference.dart';
import 'router.dart';

class LexiApp extends ConsumerWidget {
  const LexiApp({super.key});

  static const double _fontScale = 1.1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(syncControllerProvider, (_, _) {});
    final router = ref.watch(appRouterProvider);
    final themePreference =
        ref.watch(themeControllerProvider).asData?.value ??
        ThemePreference.dark;

    return MaterialApp.router(
      title: 'Lexi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeModeFor(themePreference),
      routerConfig: router,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: _ScaledTextScaler(
              parent: mediaQuery.textScaler,
              factor: _fontScale,
            ),
          ),
          child: child,
        );
      },
    );
  }
}

ThemeMode themeModeFor(ThemePreference preference) => switch (preference) {
  ThemePreference.system => ThemeMode.system,
  ThemePreference.light => ThemeMode.light,
  ThemePreference.dark => ThemeMode.dark,
};

class _ScaledTextScaler extends TextScaler {
  const _ScaledTextScaler({required this.parent, required this.factor});

  final TextScaler parent;
  final double factor;

  @override
  double scale(double fontSize) => parent.scale(fontSize * factor);

  @override
  double get textScaleFactor => parent.scale(14 * factor) / 14;

  @override
  bool operator ==(Object other) =>
      other is _ScaledTextScaler &&
      other.parent == parent &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(parent, factor);
}
