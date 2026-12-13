import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../features/profile/application/sync_controller.dart';
import 'router.dart';

class LexiApp extends ConsumerWidget {
  const LexiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(syncControllerProvider, (_, _) {});
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Lexi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      routerConfig: router,
    );
  }
}
