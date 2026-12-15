import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/domain/models/player_profile.dart';
import 'package:quiz_arena/domain/streak_rules.dart';
import 'package:quiz_arena/services/notifications/fake_notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_payload.dart';
import 'package:quiz_arena/services/notifications/notification_service.dart';
import 'package:quiz_arena/services/notifications/reminder_scheduler.dart';
import 'package:quiz_arena/services/notifications/streak_store.dart';

void main() {
  group('nextStreakWarning', () {
    final morning = DateTime(2026, 12, 15, 9);

    test('played today: no warning today, tomorrow evening instead', () {
      const streak = StreakState(dailyStreak: 4, lastPlayedDate: '2026-12-15');

      expect(nextStreakWarning(streak, morning), DateTime(2026, 12, 16, 20));
    });

    test('played yesterday: warn this evening', () {
      const streak = StreakState(dailyStreak: 4, lastPlayedDate: '2026-12-14');

      expect(nextStreakWarning(streak, morning), DateTime(2026, 12, 15, 20));
    });

    test('played yesterday but it is already past the warning time', () {
      const streak = StreakState(dailyStreak: 4, lastPlayedDate: '2026-12-14');

      expect(nextStreakWarning(streak, DateTime(2026, 12, 15, 21)), isNull);
    });

    test('a broken streak or no streak gets no warning', () {
      expect(
        nextStreakWarning(
          const StreakState(dailyStreak: 4, lastPlayedDate: '2026-12-10'),
          morning,
        ),
        isNull,
      );
      expect(nextStreakWarning(const StreakState(), morning), isNull);
    });

    test('the end of a month rolls over to the next day', () {
      const streak = StreakState(dailyStreak: 2, lastPlayedDate: '2026-12-31');

      expect(
        nextStreakWarning(streak, DateTime(2026, 12, 31, 22)),
        DateTime(2027, 1, 1, 20),
      );
    });
  });

  group('ReminderScheduler', () {
    late FakeNotificationGateway gateway;
    late NotificationService service;
    late FakeProfileRepository profiles;
    late DateTime now;

    setUp(() async {
      gateway = FakeNotificationGateway();
      service = NotificationService(gateway);
      profiles = FakeProfileRepository(
        profiles: const <PlayerProfile>[
          PlayerProfile(uid: 'me', nickname: 'Me'),
        ],
      );
      now = DateTime(2026, 12, 15, 9);
      await service.initialize();
    });

    tearDown(() async {
      service.dispose();
      await profiles.dispose();
    });

    ReminderScheduler scheduler(StreakStore store) => ReminderScheduler(
      notifications: service,
      store: store,
      profiles: profiles,
      clock: () => now,
    );

    test('the daily reminder fires every day at the set time', () async {
      await scheduler(InMemoryStreakStore())
          .start(const TimeOfDay(hour: 18, minute: 30));

      final reminder = gateway.scheduled[NotificationIds.dailyReminder]!;
      expect(reminder.dailyAt, (18, 30));
      expect(reminder.payload, 'daily_reminder');
    });

    test('a new time in Settings moves the reminder', () async {
      final reminders = scheduler(InMemoryStreakStore());
      await reminders.start(const TimeOfDay(hour: 9, minute: 0));

      await reminders.setReminderTime(const TimeOfDay(hour: 7, minute: 15));

      expect(gateway.scheduled[NotificationIds.dailyReminder]!.dailyAt, (
        7,
        15,
      ));
    });

    test('a streak from yesterday is warned about this evening', () async {
      await scheduler(
        InMemoryStreakStore(
          const StreakState(dailyStreak: 3, lastPlayedDate: '2026-12-14'),
        ),
      ).start(const TimeOfDay(hour: 9, minute: 0));

      final warning = gateway.scheduled[NotificationIds.streakWarning]!;
      expect(warning.at, DateTime(2026, 12, 15, 20));
      expect(warning.title, 'Your 3-day streak ends tonight');
      expect(warning.payload, 'streak_warning');
    });

    test('a game today skips tonight and counts the streak', () async {
      final store = InMemoryStreakStore(
        const StreakState(dailyStreak: 3, lastPlayedDate: '2026-12-14'),
      );
      final reminders = scheduler(store);
      await reminders.start(const TimeOfDay(hour: 9, minute: 0));

      await reminders.onMatchFinished(uid: 'me', isGuest: false);

      expect(
        gateway.scheduled[NotificationIds.streakWarning]!.at,
        DateTime(2026, 12, 16, 20),
      );
      final saved = await store.load();
      expect(saved.dailyStreak, 4);
      expect(playedToday(saved.lastPlayedDate, now), isTrue);
      expect((await profiles.getProfile('me'))!.lastPlayedDate, '2026-12-15');
    });

    test('a guest gets the streak warning from the phone only', () async {
      final store = InMemoryStreakStore();
      final reminders = scheduler(store);

      await reminders.onMatchFinished(uid: 'guest', isGuest: true);

      expect((await store.load()).dailyStreak, 1);
      expect(
        gateway.scheduled[NotificationIds.streakWarning]!.at,
        DateTime(2026, 12, 16, 20),
      );
    });

    test('nothing is scheduled while notifications are denied', () async {
      final denied = NotificationService(
        FakeNotificationGateway(
          permissionGranted: false,
          grantsWhenAsked: false,
        ),
      );
      addTearDown(denied.dispose);
      await denied.requestPermission();
      final reminders = ReminderScheduler(
        notifications: denied,
        store: InMemoryStreakStore(),
        profiles: profiles,
        clock: () => now,
      );

      await reminders.start(const TimeOfDay(hour: 9, minute: 0));
      await reminders.onMatchFinished(uid: 'me', isGuest: false);

      expect(gateway.scheduled, isEmpty);
    });
  });
}
