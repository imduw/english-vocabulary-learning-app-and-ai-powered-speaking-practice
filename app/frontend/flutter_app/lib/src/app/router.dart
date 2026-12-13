import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/learning_plan_screen.dart';
import '../features/ocr/presentation/ocr_result_screen.dart';
import '../features/ocr/presentation/ocr_scan_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile/presentation/edit_profile_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/settings_screen.dart';
import '../features/review/presentation/review_result_screen.dart';
import '../features/review/presentation/review_session_screen.dart';
import '../features/roleplay/presentation/roleplay_screen.dart';
import '../features/roleplay/presentation/roleplay_preview_screen.dart';
import '../features/roleplay/presentation/roleplay_result_screen.dart';
import '../features/speaking/presentation/speaking_feedback_screen.dart';
import '../features/speaking/presentation/speaking_practice_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/vocabulary/presentation/flashcard_detail_screen.dart';
import '../features/vocabulary/presentation/flashcard_form_screen.dart';
import '../features/vocabulary/presentation/vocabulary_list_screen.dart';
import 'main_shell_scaffold.dart';
import 'route_paths.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShellScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.vocabulary,
                builder: (_, _) => const VocabularyListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.learningPlan,
        builder: (_, _) => const LearningPlanScreen(),
      ),
      GoRoute(
        path: AppRoutes.ocrScan,
        builder: (_, _) => const OcrScanScreen(),
      ),
      GoRoute(
        path: AppRoutes.ocrResult,
        builder: (_, _) => const OcrResultScreen(),
      ),
      GoRoute(
        path: AppRoutes.flashcardForm,
        builder: (_, state) => FlashcardFormScreen(
          cardId: state.uri.queryParameters['id'],
          initialWord: state.uri.queryParameters['word'],
          initialMeaning: state.uri.queryParameters['meaning'],
          initialPhonetic: state.uri.queryParameters['phonetic'],
          initialExample: state.uri.queryParameters['example'],
          fromOcr: state.uri.queryParameters['fromOcr'] == 'true',
        ),
      ),
      GoRoute(
        path: AppRoutes.flashcardDetail,
        builder: (_, state) => FlashcardDetailScreen(
          cardId: state.uri.queryParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.review,
        builder: (_, _) => const ReviewSessionScreen(),
      ),
      GoRoute(
        path: AppRoutes.reviewResult,
        builder: (_, _) => const ReviewResultScreen(),
      ),
      GoRoute(
        path: AppRoutes.speaking,
        builder: (_, _) => const SpeakingPracticeScreen(),
      ),
      GoRoute(
        path: AppRoutes.speakingFeedback,
        builder: (_, _) => const SpeakingFeedbackScreen(),
      ),
      GoRoute(
        path: AppRoutes.aiRoleplay,
        builder: (_, state) => AiRoleplayScreen(
          fallbackLocation: state.extra is String
              ? state.extra as String
              : AppRoutes.home,
        ),
      ),
      GoRoute(
        path: AppRoutes.aiRoleplayPreview,
        builder: (_, _) => const AiRoleplayPreviewScreen(),
      ),
      GoRoute(
        path: AppRoutes.aiRoleplayResult,
        builder: (_, _) => const AiRoleplayResultScreen(),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
    ],
  );
});
