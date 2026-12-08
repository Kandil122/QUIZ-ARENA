import 'package:flutter/material.dart';

import '../../core/settings/settings_repository.dart';

class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({required SettingsRepository repository})
    : _repository = repository,
      _settings = repository.load();

  final SettingsRepository _repository;
  AppSettings _settings;

  AppSettings get settings => _settings;

  Future<void> setThemeMode(ThemeMode themeMode) async {
    if (_settings.themeMode == themeMode) return;
    await _repository.setThemeMode(themeMode);
    _settings = _settings.copyWith(themeMode: themeMode);
    notifyListeners();
  }

  Future<void> setVoiceEnabled(bool enabled) async {
    if (_settings.voiceEnabled == enabled) return;
    await _repository.setVoiceEnabled(enabled);
    _settings = _settings.copyWith(voiceEnabled: enabled);
    notifyListeners();
  }

  Future<void> setReminderTime(TimeOfDay time) async {
    if (_settings.reminderTime == time) return;
    await _repository.setReminderTime(time);
    _settings = _settings.copyWith(reminderTime: time);
    notifyListeners();
  }
}
