import 'package:flutter/material.dart';

import '../../data/streak/daily_streak_keeper.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/streak_rules.dart';
import 'notification_gateway.dart';
import 'notification_payload.dart';
import 'notification_service.dart';
import 'streak_store.dart';

/// When the streak warning goes off, in the evening.
const TimeOfDay streakWarningTime = TimeOfDay(hour: 20, minute: 0);

/// When to warn that [streak] is about to end, or null for no warning.
///
/// The streak ends at midnight after a day with no game. So:
/// - played today ([playedToday]): nothing is at risk today, warn tomorrow
///   evening (this is moved again after tomorrow's game);
/// - last played yesterday: warn this evening, if it's not past already;
/// - no streak, or it's already broken: no warning.
DateTime? nextStreakWarning(
  StreakState streak,
  DateTime localNow, {
  TimeOfDay at = streakWarningTime,
}) {
  if (streak.dailyStreak <= 0 || streak.lastPlayedDate == null) return null;
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  DateTime atDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, at.hour, at.minute);

  if (playedToday(streak.lastPlayedDate, localNow)) {
    return atDay(DateTime(today.year, today.month, today.day + 1));
  }
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  if (streak.lastPlayedDate != calendarDay(yesterday)) return null;
  final tonight = atDay(today);
  return localNow.isBefore(tonight) ? tonight : null;
}

/// Daily reminder and streak warning (D-15.3). Owner: Member D.
///
/// The reminder repeats every day at the time chosen in Settings. The
/// streak warning is a one-off, moved after every finished game, so it
/// stays quiet on a day the player already played.
class ReminderScheduler {
  ReminderScheduler({
    required this._notifications,
    required this._store,
    required this._profiles,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final NotificationService _notifications;
  final StreakStore _store;
  final ProfileRepository _profiles;
  final DateTime Function() _clock;

  DailyStreakKeeper? _keeper;
  TimeOfDay? _reminderTime;

  /// The phone's streak, after [start].
  StreakState get streak => _keeper?.local ?? const StreakState();

  Future<DailyStreakKeeper> _loadKeeper() async => _keeper ??=
      DailyStreakKeeper(profiles: _profiles, stored: await _store.load());

  /// Schedules both notifications. Call once notifications are allowed.
  Future<void> start(TimeOfDay reminderTime) async {
    await _loadKeeper();
    await setReminderTime(reminderTime);
    await _scheduleStreakWarning();
  }

  /// Moves the daily reminder to [time] (Settings).
  Future<void> setReminderTime(TimeOfDay time) async {
    _reminderTime = time;
    await _notifications.cancel(NotificationIds.dailyReminder);
    await _notifications.scheduleDaily(
      id: NotificationIds.dailyReminder,
      title: 'Time for a quiz',
      body: "Today's daily challenge is waiting for you.",
      hour: time.hour,
      minute: time.minute,
      channel: NotificationChannel.reminders,
      payload: const NotificationPayload.dailyReminder().encode(),
    );
  }

  /// After every finished game: counts today for the streak (D-18), saves
  /// it on the phone and in the profile, and moves the streak warning.
  Future<void> onMatchFinished({
    required String? uid,
    required bool isGuest,
  }) async {
    final keeper = await _loadKeeper();
    await keeper.recordFinishedGame(
      uid: uid,
      isGuest: isGuest,
      localNow: _clock(),
      online: true,
    );
    await _store.save(keeper.local);
    await _scheduleStreakWarning();
  }

  /// Writes a streak that could not be uploaded before (offline game).
  Future<void> syncStreak(String uid) async {
    final keeper = await _loadKeeper();
    try {
      await keeper.sync(uid);
    } catch (error) {
      debugPrint('Streak: sync failed, kept for later: $error');
    }
  }

  TimeOfDay? get reminderTime => _reminderTime;

  Future<void> _scheduleStreakWarning() async {
    await _notifications.cancel(NotificationIds.streakWarning);
    final state = streak;
    final at = nextStreakWarning(state, _clock());
    if (at == null) return;
    await _notifications.scheduleOnce(
      id: NotificationIds.streakWarning,
      title: 'Your ${state.dailyStreak}-day streak ends tonight',
      body: 'Play one game before midnight to keep it going.',
      at: at,
      channel: NotificationChannel.reminders,
      payload: const NotificationPayload.streakWarning().encode(),
    );
  }
}
