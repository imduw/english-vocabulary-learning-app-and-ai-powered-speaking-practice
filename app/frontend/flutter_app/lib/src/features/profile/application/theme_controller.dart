import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/theme_preference_repository.dart';
import '../domain/theme_preference.dart';

class ThemeController extends AsyncNotifier<ThemePreference> {
  @override
  Future<ThemePreference> build() =>
      ref.watch(themePreferenceRepositoryProvider).read();

  Future<void> setPreference(ThemePreference preference) async {
    final previous = state.asData?.value ?? ThemePreference.system;
    state = AsyncData(preference);
    try {
      await ref.read(themePreferenceRepositoryProvider).write(preference);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

final themeControllerProvider =
    AsyncNotifierProvider<ThemeController, ThemePreference>(
      ThemeController.new,
    );
