import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../domain/theme_preference.dart';

class ThemePreferenceSelector extends StatelessWidget {
  const ThemePreferenceSelector({
    super.key,
    required this.preference,
    required this.onChanged,
  });

  final ThemePreference preference;
  final ValueChanged<ThemePreference> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        mode: ThemePreference.light,
        title: 'Sáng',
        subtitle: 'Giao diện sáng',
        icon: Icons.light_mode_rounded,
      ),
      (
        mode: ThemePreference.dark,
        title: 'Tối',
        subtitle: 'Giao diện tối',
        icon: Icons.dark_mode_rounded,
      ),
      (
        mode: ThemePreference.system,
        title: 'Theo hệ thống',
        subtitle: 'Tự động theo giao diện thiết bị',
        icon: Icons.settings_brightness_rounded,
      ),
    ];

    return Column(
      children: [
        for (final option in options)
          _ThemePreferenceOption(
            title: option.title,
            subtitle: option.subtitle,
            icon: option.icon,
            selected: preference == option.mode,
            onTap: () => onChanged(option.mode),
          ),
      ],
    );
  }
}

class _ThemePreferenceOption extends StatelessWidget {
  const _ThemePreferenceOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 11,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colors.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.sectionTitle),
                    Text(subtitle, style: AppTypography.kicker),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? colors.primary : colors.textMuted,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
