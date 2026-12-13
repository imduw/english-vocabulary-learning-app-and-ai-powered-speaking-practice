import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/lexi_tag.dart';
import '../../auth/application/auth_controller.dart';

/// 01 · Splash Screen
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;
  late Future<void> _restoreFuture;

  @override
  void initState() {
    super.initState();
    _restoreFuture = Future<void>.delayed(
      Duration.zero,
      () => ref.read(authControllerProvider.notifier).restoreSession(),
    );
    _timer = Timer(const Duration(milliseconds: 900), _navigateNext);
  }

  Future<void> _navigateNext() async {
    await _restoreFuture;
    if (!mounted) return;
    final auth = ref.read(authControllerProvider);
    if (auth.canAccessApp) {
      context.go(AppRoutes.home);
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  gradient: AppColors.logoGradient,
                  borderRadius: BorderRadius.circular(AppRadius.logoSplash),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.of(context).primary
                          .withValues(alpha: 0.35),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text(
                  'L',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              RichText(
                text: TextSpan(
                  style: AppTypography.brandSplash,
                  children: [
                    const TextSpan(text: 'lexi'),
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: AppColors.of(context).primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text('Học từ vựng qua ngữ cảnh.', style: AppTypography.kicker),
              const SizedBox(height: 72),
              const LexiProgressBar(value: 0.72),
              const SizedBox(height: 10),
              Text(
                'Đang chuẩn bị không gian học tập của bạn…',
                style: AppTypography.note,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
