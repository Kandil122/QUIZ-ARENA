import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errors/app_exception.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.voiceEnabled = false,
    this.reminderTime = const TimeOfDay(hour: 9, minute: 0),
  });

  final ThemeMode themeMode;
  final bool voiceEnabled;
  final TimeOfDay reminderTime;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? voiceEnabled,
    TimeOfDay? reminderTime,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
    );
  }
}

abstract interface class SettingsRepository {
  AppSettings load();

  Future<void> setThemeMode(ThemeMode themeMode);

  Future<void> setVoiceEnabled(bool enabled);

  Future<void> setReminderTime(TimeOfDay time);
}

class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository(this._preferences);

  static const String _themeModeKey = 'settings.themeMode';
  static const String _voiceEnabledKey = 'settings.voiceEnabled';
  static const String _reminderMinutesKey = 'settings.reminderMinutes';
  static const int _defaultReminderMinutes = 9 * 60;

  final SharedPreferences _preferences;

  @override
  AppSettings load() {
    final themeModeName = _preferences.getString(_themeModeKey);
    final reminderMinutes = _preferences.getInt(_reminderMinutesKey);

    return AppSettings(
      themeMode: _readThemeMode(themeModeName),
      voiceEnabled: _preferences.getBool(_voiceEnabledKey) ?? false,
      reminderTime: _readReminderTime(reminderMinutes),
    );
  }

  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {
    final saved = await _preferences.setString(_themeModeKey, themeMode.name);
    if (!saved) throw const Storage('The theme preference could not be saved.');
  }

  @override
  Future<void> setVoiceEnabled(bool enabled) async {
    final saved = await _preferences.setBool(_voiceEnabledKey, enabled);
    if (!saved) throw const Storage('The voice preference could not be saved.');
  }

  @override
  Future<void> setReminderTime(TimeOfDay time) async {
    final minutes = time.hour * 60 + time.minute;
    final saved = await _preferences.setInt(_reminderMinutesKey, minutes);
    if (!saved) {
      throw const Storage('The reminder time could not be saved.');
    }
  }

  ThemeMode _readThemeMode(String? name) {
    return switch (name) {
      null => ThemeMode.system,
      'system' => ThemeMode.system,
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => throw const Storage('The saved theme preference is invalid.'),
    };
  }

  TimeOfDay _readReminderTime(int? minutes) {
    final value = minutes ?? _defaultReminderMinutes;
    if (value < 0 || value >= 24 * 60) {
      throw const Storage('The saved reminder time is invalid.');
    }
    return TimeOfDay(hour: value ~/ 60, minute: value % 60);
  }
}

class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository({
    AppSettings initialSettings = const AppSettings(),
  }) : _settings = initialSettings;

  AppSettings _settings;

  @override
  AppSettings load() => _settings;

  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {
    _settings = _settings.copyWith(themeMode: themeMode);
  }

  @override
  Future<void> setVoiceEnabled(bool enabled) async {
    _settings = _settings.copyWith(voiceEnabled: enabled);
  }

  @override
  Future<void> setReminderTime(TimeOfDay time) async {
    _settings = _settings.copyWith(reminderTime: time);
  }
}
