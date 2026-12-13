import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/application/auth_controller.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.icon,
    required this.badge,
    required this.title,
    required this.description,
    required this.cta,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String description;
  final String cta;
}

/// 02 · Onboarding Screen (3 slides)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      icon: Icons.photo_camera_rounded,
      badge: '01 / 03',
      title: 'Học từ thế giới quanh bạn',
      description:
          'Chụp sách, biển báo hay bất kỳ đoạn văn tiếng Anh nào để bắt đầu.',
      cta: 'Tiếp tục',
    ),
    _OnboardingSlideData(
      icon: Icons.auto_stories_rounded,
      badge: '02 / 03',
      title: 'Lưu từ theo ngữ cảnh thực tế',
      description: 'Chạm vào từ mới trong văn bản đã quét để xem nghĩa và lưu thành Flashcard.',
      cta: 'Tiếp tục',
    ),
    _OnboardingSlideData(
      icon: Icons.record_voice_over_rounded,
      badge: '03 / 03',
      title: 'Ôn tập & Luyện nói cùng AI',
      description: 'Ghi nhớ lâu hơn với Spaced Repetition và thực hành hội thoại thực tế.',
      cta: 'Bắt đầu ngay',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _skip() {
    ref.read(authControllerProvider.notifier).completeOnboarding();
    context.go(AppRoutes.home);
  }

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.animateToPage(
        _currentPage + 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      ref.read(authControllerProvider.notifier).completeOnboarding();
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _skip,
                  child: Text('Skip', style: AppTypography.link),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) =>
                      setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    final item = _slides[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          height: 255,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: AppColors.onboardingGradient(context),
                            borderRadius: BorderRadius.circular(
                              AppRadius.sheet,
                            ),
                            border: Border.all(
                              color: AppColors.of(context).line,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: AppColors.of(context).surface,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: AppColors.of(context).line,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.of(context).primary
                                      .withValues(alpha: 0.25),
                                  blurRadius: 30,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Icon(
                              item.icon,
                              size: 44,
                              color: AppColors.of(context).primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        LexiTag(label: item.badge, tone: LexiTagTone.info),
                        const SizedBox(height: 14),
                        Text(
                          item.title,
                          style: AppTypography.screenTitle.copyWith(
                            fontSize: 24,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.description,
                          style: AppTypography.meaning,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _currentPage;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: LexiFilterChip(
                      label: active ? '●' : '○',
                      selected: active,
                      onTap: () => _pageController.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
              LexiButton(
                label: slide.cta,
                icon: Icons.arrow_forward_rounded,
                fullWidth: true,
                onPressed: _next,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
