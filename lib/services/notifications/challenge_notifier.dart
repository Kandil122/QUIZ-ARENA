import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/challenge_compare.dart';
import '../../domain/models/challenge.dart';
import '../../domain/repositories/challenge_repository.dart';
import 'notification_gateway.dart';
import 'notification_payload.dart';
import 'notification_service.dart';
import 'seen_challenges_store.dart';

/// Posts "challenge received" and "result ready" from the challenge
/// listeners of D-12. Owner: Member D.
///
/// - A new pending challenge in the incoming list → challenge received.
/// - A sent challenge that becomes completed → result ready.
///
/// Each challenge is announced once. What was already there the first
/// time a player uses this phone is not announced at all.
class ChallengeNotifier {
  ChallengeNotifier({
    required this._challenges,
    required this._notifications,
    required this._store,
  });

  final ChallengeRepository _challenges;
  final NotificationService _notifications;
  final SeenChallengesStore _store;

  String? _uid;
  SeenChallenges? _seen;
  bool _baselineIncoming = false;
  bool _baselineSent = false;
  StreamSubscription<List<Challenge>>? _incomingSub;
  StreamSubscription<List<Challenge>>? _sentSub;

  /// The player whose challenges are watched, or null.
  String? get uid => _uid;

  /// Starts watching [uid]'s challenges. Calling it again for the same
  /// player does nothing.
  Future<void> start(String uid) async {
    if (_uid == uid) return;
    await stop();
    _uid = uid;

    SeenChallenges? stored;
    try {
      stored = await _store.load(uid);
    } catch (error) {
      debugPrint('Notifications: seen challenges not loaded: $error');
    }
    if (_uid != uid) return; // stopped while loading
    _seen = stored ?? SeenChallenges();
    // First run for this player: what is already there is not news.
    _baselineIncoming = stored == null;
    _baselineSent = stored == null;

    _incomingSub = _challenges
        .watchIncoming(uid)
        .listen(
          (list) => unawaited(_onIncoming(uid, list)),
          onError: _logError,
        );
    _sentSub = _challenges
        .watchSent(uid)
        .listen((list) => unawaited(_onSent(uid, list)), onError: _logError);
  }

  /// Stops watching, for example after sign-out.
  Future<void> stop() async {
    _uid = null;
    _seen = null;
    await _incomingSub?.cancel();
    await _sentSub?.cancel();
    _incomingSub = null;
    _sentSub = null;
  }

  Future<void> _onIncoming(String uid, List<Challenge> list) async {
    final seen = _seen;
    if (seen == null || _uid != uid) return;
    final baseline = _baselineIncoming;
    _baselineIncoming = false;

    final fresh = <Challenge>[
      for (final challenge in list)
        if (!challenge.isCompleted && !seen.received.contains(challenge.id))
          challenge,
    ];
    // Only ids still in the latest 30 matter; older ones never come back.
    seen.received.retainAll(list.map((c) => c.id));
    seen.received.addAll(fresh.map((c) => c.id));
    await _save(uid, seen);
    if (baseline) return;

    for (final challenge in fresh) {
      await _notifications.show(
        id: NotificationIds.forChallenge(
          NotificationType.challengeReceived,
          challenge.id,
        ),
        title: '${challenge.fromNickname} challenged you',
        body: _receivedBody(challenge),
        channel: NotificationChannel.challenges,
        payload: NotificationPayload.challengeReceived(challenge.id).encode(),
      );
    }
  }

  Future<void> _onSent(String uid, List<Challenge> list) async {
    final seen = _seen;
    if (seen == null || _uid != uid) return;
    final baseline = _baselineSent;
    _baselineSent = false;

    final done = <Challenge>[
      for (final challenge in list)
        if (challenge.isCompleted && !seen.results.contains(challenge.id))
          challenge,
    ];
    seen.results.retainAll(list.map((c) => c.id));
    seen.results.addAll(done.map((c) => c.id));
    await _save(uid, seen);
    if (baseline) return;

    for (final challenge in done) {
      await _notifications.show(
        id: NotificationIds.forChallenge(
          NotificationType.resultReady,
          challenge.id,
        ),
        title: '${challenge.toNickname} played your challenge',
        body: resultBody(challenge, uid),
        channel: NotificationChannel.challenges,
        payload: NotificationPayload.resultReady(challenge.id).encode(),
      );
    }
  }

  static String _receivedBody(Challenge challenge) {
    final topic = challenge.categoryName;
    final where = topic == null ? '' : ' in $topic';
    return 'Beat ${challenge.fromResult.points} points$where. Tap to play.';
  }

  /// "You won 120 to 90." from the challenger's side.
  @visibleForTesting
  static String resultBody(Challenge challenge, String uid) {
    final mine = challenge.resultOf(uid)?.points ?? 0;
    final theirs = challenge.opponentResultOf(uid)?.points ?? 0;
    return switch (challenge.comparisonFor(uid)?.outcome) {
      ChallengeOutcome.win => 'You won $mine to $theirs.',
      ChallengeOutcome.loss => 'You lost $mine to $theirs.',
      _ => "It's a draw at $mine points.",
    };
  }

  Future<void> _save(String uid, SeenChallenges seen) async {
    try {
      await _store.save(uid, seen);
    } catch (error) {
      debugPrint('Notifications: seen challenges not saved: $error');
    }
  }

  static void _logError(Object error) =>
      debugPrint('Notifications: challenge listener failed: $error');
}

extension on Challenge {
  String get id => challengeId;
}
