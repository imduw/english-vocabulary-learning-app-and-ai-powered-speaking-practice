import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/network/connectivity_provider.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/widgets/lexi_bottom_nav_bar.dart';
import 'route_paths.dart';

/// Main shell hosting Home, Vocabulary, and Profile tabs, plus an Offline banner.
class MainShellScaffold extends ConsumerWidget {
  const MainShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  int get _uiTabIndex => switch (navigationShell.currentIndex) {
        0 => 0, // Home
        1 => 1, // Từ vựng
        2 => 3, // Cá nhân (index 2 in UI is Ôn tập)
        _ => 0,
      };

  void _onTap(BuildContext context, int uiIndex) {
    if (uiIndex == 2) {
      context.push(AppRoutes.review);
      return;
    }
    final branchIndex = switch (uiIndex) {
      0 => 0,
      1 => 1,
      3 => 2,
      _ => 0,
    };
    navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider).value ?? true;

    return Scaffold(
      body: Column(
        children: [
          if (!isOnline)
            SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                color: AppColors.orangeSoft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 16,
                      color: AppColors.orangeText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chế độ Offline — Dữ liệu sẽ tự động đồng bộ khi có mạng.',
                        style: AppTypography.note.copyWith(
                          color: AppColors.orangeText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: LexiBottomNavBar(
        currentIndex: _uiTabIndex,
        onTap: (index) => _onTap(context, index),
      ),
    );
  }
}
