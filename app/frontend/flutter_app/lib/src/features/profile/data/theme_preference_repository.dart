import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/theme_preference.dart';

abstract interface class ThemePreferenceRepository {
  Future<ThemePreference> read();
  Future<void> write(ThemePreference preference);
}

class SharedPreferencesThemePreferenceRepository
    implements ThemePreferenceRepository {
  static const _key = 'lexi_theme_preference';

  @override
  Future<ThemePreference> read() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_key);
    return ThemePreference.values.firstWhere(
      (preference) => preference.name == stored,
      orElse: () => ThemePreference.dark,
    );
  }

  @override
  Future<void> write(ThemePreference preference) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_key, preference.name);
    if (!saved) throw StateError('Unable to save the theme preference');
  }
}

final themePreferenceRepositoryProvider = Provider<ThemePreferenceRepository>(
  (_) => SharedPreferencesThemePreferenceRepository(),
);
