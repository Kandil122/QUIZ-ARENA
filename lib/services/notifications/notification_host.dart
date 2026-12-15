import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../app/session/player_session.dart';
import 'challenge_notifier.dart';
import 'notification_service.dart';

/// Connects notifications to the running app. Owner: Member D.
///
/// It sets the plugin up once and asks for the permission the first time
/// a player is signed in, so the system dialog never covers the splash or
/// the sign-in screen. While a registered player is signed in, their
/// challenges are watched for new challenges and results.
class NotificationHost extends StatefulWidget {
  const NotificationHost({required this.child, super.key});

  final Widget child;

  @override
  State<NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends State<NotificationHost> {
  late final NotificationService _service = context.read<NotificationService>();
  late final PlayerSession _session = context.read<PlayerSession>();
  late final ChallengeNotifier _challenges = context.read<ChallengeNotifier>();

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    await _service.initialize();
    if (!mounted) return;
    _session.addListener(_onSessionChanged);
    _onSessionChanged();
  }

  void _onSessionChanged() {
    if (_session.isSignedIn) unawaited(_service.requestPermission());
    // Only registered players have challenges (guests can't).
    final uid = _session.user?.uid;
    if (_session.canCompete && uid != null) {
      unawaited(_challenges.start(uid));
    } else {
      unawaited(_challenges.stop());
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
