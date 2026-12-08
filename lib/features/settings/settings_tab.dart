import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/theme_extensions.dart';
import 'settings_view_model.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsViewModel = context.watch<SettingsViewModel>();
    final settings = settingsViewModel.settings;
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();

    return ListView(
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        Text('Appearance', style: theme.textTheme.headlineSmall),
        SizedBox(height: spacing.md),
        Text('Theme', style: theme.textTheme.titleMedium),
        SizedBox(height: spacing.sm),
        SegmentedButton<ThemeMode>(
          segments: const <ButtonSegment<ThemeMode>>[
            ButtonSegment<ThemeMode>(
              value: ThemeMode.system,
              label: Text('System'),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.light,
              label: Text('Light'),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.dark,
              label: Text('Dark'),
            ),
          ],
          selected: <ThemeMode>{settings.themeMode},
          onSelectionChanged: (selection) => unawaited(
            _saveSetting(
              context,
              () => settingsViewModel.setThemeMode(selection.single),
            ),
          ),
        ),
        SizedBox(height: spacing.md),
        const Divider(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Voice questions'),
          subtitle: const Text('Read questions aloud'),
          value: settings.voiceEnabled,
          onChanged: (enabled) => unawaited(
            _saveSetting(
              context,
              () => settingsViewModel.setVoiceEnabled(enabled),
            ),
          ),
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Daily reminder'),
          subtitle: const Text('Choose when your daily reminder arrives.'),
          trailing: Text(
            MaterialLocalizations.of(context)
                .formatTimeOfDay(settings.reminderTime),
            style: theme.textTheme.titleMedium,
          ),
          onTap: () =>
              unawaited(_chooseReminderTime(context, settingsViewModel)),
        ),
      ],
    );
  }

  Future<void> _chooseReminderTime(
    BuildContext context,
    SettingsViewModel settingsViewModel,
  ) async {
    final time = await showTimePicker(
      context: context,
      initialTime: settingsViewModel.settings.reminderTime,
    );
    if (time == null || !context.mounted) return;
    await _saveSetting(context, () => settingsViewModel.setReminderTime(time));
  }

  Future<void> _saveSetting(
    BuildContext context,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } on Storage {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this setting.')),
      );
    }
  }
}
