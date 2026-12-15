import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/streak_rules.dart';

/// Keeps the phone's copy of the daily streak (D-18) between app runs, so
/// the streak warning knows whether the player already played today.
/// Owner: Member D.
abstract interface class StreakStore {
  Future<StreakState> load();

  Future<void> save(StreakState state);
}

class InMemoryStreakStore implements StreakStore {
  InMemoryStreakStore([this._state = const StreakState()]);

  StreakState _state;

  @override
  Future<StreakState> load() async => _state;

  @override
  Future<void> save(StreakState state) async => _state = state;
}

class SharedPreferencesStreakStore implements StreakStore {
  SharedPreferencesStreakStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static const String _streakKey = 'streak.daily';
  static const String _bestKey = 'streak.best';
  static const String _lastPlayedKey = 'streak.lastPlayedDate';

  @override
  Future<StreakState> load() async => StreakState(
    dailyStreak: await _preferences.getInt(_streakKey) ?? 0,
    bestDailyStreak: await _preferences.getInt(_bestKey) ?? 0,
    lastPlayedDate: await _preferences.getString(_lastPlayedKey),
  );

  @override
  Future<void> save(StreakState state) async {
    await _preferences.setInt(_streakKey, state.dailyStreak);
    await _preferences.setInt(_bestKey, state.bestDailyStreak);
    final last = state.lastPlayedDate;
    if (last == null) {
      await _preferences.remove(_lastPlayedKey);
    } else {
      await _preferences.setString(_lastPlayedKey, last);
    }
  }
}
