import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/src/app/app.dart';
import 'package:flutter_app/src/core/theme/app_theme.dart';
import 'package:flutter_app/src/features/profile/application/theme_controller.dart';
import 'package:flutter_app/src/features/profile/data/theme_preference_repository.dart';
import 'package:flutter_app/src/features/profile/domain/theme_preference.dart';
import 'package:flutter_app/src/features/profile/presentation/theme_preference_selector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'theme preference defaults to dark and persists across instances',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repository = SharedPreferencesThemePreferenceRepository();

      expect(await repository.read(), ThemePreference.dark);
      await repository.write(ThemePreference.dark);

      expect(
        await SharedPreferencesThemePreferenceRepository().read(),
        ThemePreference.dark,
      );
    },
  );

  test('theme controller restores the saved selection after restart', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesThemePreferenceRepository();
    final firstContainer = ProviderContainer(
      overrides: [
        themePreferenceRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(firstContainer.dispose);

    expect(
      await firstContainer.read(themeControllerProvider.future),
      ThemePreference.dark,
    );
    await firstContainer
        .read(themeControllerProvider.notifier)
        .setPreference(ThemePreference.light);
    expect(
      firstContainer.read(themeControllerProvider).asData?.value,
      ThemePreference.light,
    );

    final restartedContainer = ProviderContainer(
      overrides: [
        themePreferenceRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(restartedContainer.dispose);
    expect(
      await restartedContainer.read(themeControllerProvider.future),
      ThemePreference.light,
    );
  });

  testWidgets('theme options change the active appearance immediately', (
    tester,
  ) async {
    var preference = ThemePreference.light;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeModeFor(preference),
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  Text(Theme.of(context).brightness.name),
                  ThemePreferenceSelector(
                    preference: preference,
                    onChanged: (next) => setState(() => preference = next),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('light'), findsOneWidget);
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
    expect(preference, ThemePreference.dark);
  });

  testWidgets('system theme mode follows device brightness changes', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeModeFor(ThemePreference.system),
        home: Builder(
          builder: (context) =>
              Scaffold(body: Text(Theme.of(context).brightness.name)),
        ),
      ),
    );
    expect(find.text('light'), findsOneWidget);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
  });
}
