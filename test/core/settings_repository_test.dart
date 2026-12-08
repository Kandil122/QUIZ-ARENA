import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('loads defaults when no settings have been saved', () async {
    final preferences = await SharedPreferences.getInstance();
    final settings = SharedPreferencesSettingsRepository(preferences).load();

    expect(settings.themeMode, ThemeMode.system);
    expect(settings.voiceEnabled, isFalse);
    expect(settings.reminderTime, const TimeOfDay(hour: 9, minute: 0));
  });

  test('saves and restores all theme modes', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = SharedPreferencesSettingsRepository(preferences);

    for (final mode in ThemeMode.values) {
      await repository.setThemeMode(mode);

      expect(
        SharedPreferencesSettingsRepository(preferences).load().themeMode,
        mode,
      );
    }
  });

  test('saves and restores voice enabled state', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = SharedPreferencesSettingsRepository(preferences);

    await repository.setVoiceEnabled(true);
    expect(
      SharedPreferencesSettingsRepository(preferences).load().voiceEnabled,
      isTrue,
    );

    await repository.setVoiceEnabled(false);
    expect(
      SharedPreferencesSettingsRepository(preferences).load().voiceEnabled,
      isFalse,
    );
  });

  test('saves and restores reminder time', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = SharedPreferencesSettingsRepository(preferences);
    const time = TimeOfDay(hour: 20, minute: 35);

    await repository.setReminderTime(time);

    expect(
      SharedPreferencesSettingsRepository(preferences).load().reminderTime,
      time,
    );
  });
}
