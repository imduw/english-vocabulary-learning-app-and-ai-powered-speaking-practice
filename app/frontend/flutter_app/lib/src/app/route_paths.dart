/// Route paths matching the Lexi UX/UI Specification.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String forgotPassword = '/auth/forgot-password';

  // Main shell tabs
  static const String home = '/home';
  static const String vocabulary = '/vocabulary';
  static const String profile = '/profile';

  // Child screens (with AppBar Back button)
  static const String learningPlan = '/learning-plan';
  static const String ocrScan = '/ocr/scan';
  static const String ocrResult = '/ocr/result';
  static const String flashcardForm = '/vocabulary/form';
  static const String flashcardDetail = '/vocabulary/detail';
  static const String review = '/review';
  static const String reviewResult = '/review/result';
  static const String speaking = '/speaking';
  static const String speakingFeedback = '/speaking/feedback';
  static const String aiRoleplay = '/ai-roleplay';
  static const String aiRoleplayPreview = '/ai-roleplay/preview';
  static const String aiRoleplayResult = '/ai-roleplay/result';
  static const String editProfile = '/profile/edit';
  static const String settings = '/settings';
}
