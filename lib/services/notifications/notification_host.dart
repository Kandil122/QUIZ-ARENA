import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/session/player_session.dart';
import '../../features/settings/settings_view_model.dart';
import 'challenge_notifier.dart';
import 'notification_service.dart';
import 'reminder_scheduler.dart';

/// Connects notifications to the running app. Owner: Member D.
///
/// It sets the plugin up once and asks for the permission the first time
/// a player is signed in, so the system dialog never covers the splash or
/// the sign-in screen. While a registered player is signed in, their
/// challenges are watched for new challenges and results. Once
/// notifications are allowed, the daily reminder and the streak warning
/// are scheduled, and the reminder follows the time set in Settings.
class NotificationHost extends StatefulWidget {
  const NotificationHost({
    required this.settings,
    required this.child,
    super.key,
  });

  /// A's settings (A-06): the daily reminder time comes from here.
  final SettingsViewModel settings;
  final Widget child;

  @override
  State<NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends State<NotificationHost> {
  late final NotificationService _service = context.read<NotificationService>();
  late final PlayerSession _session = context.read<PlayerSession>();
  late final ChallengeNotifier _challenges = context.read<ChallengeNotifier>();
  late final ReminderScheduler _reminders = context.read<ReminderScheduler>();
  TimeOfDay? _scheduledReminder;
  bool _remindersStarted = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    await _service.initialize();
    if (!mounted) return;
    _session.addListener(_onSessionChanged);
    widget.settings.addListener(_onSettingsChanged);
    _onSessionChanged();
  }

  void _onSessionChanged() {
    if (_session.isSignedIn) unawaited(_askThenSchedule());
    // Only registered players have challenges (guests can't).
    final uid = _session.user?.uid;
    if (_session.canCompete && uid != null) {
      unawaited(_challenges.start(uid));
      unawaited(_reminders.syncStreak(uid));
    } else {
      unawaited(_challenges.stop());
    }
  }

  Future<void> _askThenSchedule() async {
    final allowed = await _service.requestPermission();
    if (!allowed || _remindersStarted || !mounted) return;
    _remindersStarted = true;
    _scheduledReminder = widget.settings.settings.reminderTime;
    await _reminders.start(_scheduledReminder!);
  }

  /// A new reminder time in Settings moves the daily reminder.
  void _onSettingsChanged() {
    final time = widget.settings.settings.reminderTime;
    if (!_remindersStarted || time == _scheduledReminder) return;
    _scheduledReminder = time;
    unawaited(_reminders.setReminderTime(time));
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
