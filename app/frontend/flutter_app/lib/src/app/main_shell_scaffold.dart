import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/lexi_bottom_nav_bar.dart';
import 'route_paths.dart';

/// Main shell hosting Home, Vocabulary, and Profile tabs.
/// Tapping the Review tab pushes the full-screen Review route so Back returns
/// to the previous tab as specified.
class MainShellScaffold extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: LexiBottomNavBar(
        currentIndex: _uiTabIndex,
        onTap: (index) => _onTap(context, index),
      ),
    );
  }
}

