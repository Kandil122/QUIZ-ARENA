import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/leaderboard_entry.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import 'week_id.dart';

enum LeaderboardTab { global, weekly }

/// What one leaderboard tab is showing.
@immutable
class LeaderboardState {
  const LeaderboardState.loading()
    : entries = const <LeaderboardEntry>[],
      loading = true,
      errorMessage = null;

  const LeaderboardState.loaded(this.entries)
    : loading = false,
      errorMessage = null;

  const LeaderboardState.failed(String this.errorMessage)
    : entries = const <LeaderboardEntry>[],
      loading = false;

  final List<LeaderboardEntry> entries;
  final bool loading;
  final String? errorMessage;

  bool get isEmpty => !loading && errorMessage == null && entries.isEmpty;
}

/// Global and weekly rankings for the leaderboards screen. Owner: Member D.
///
/// Listens to both [LeaderboardRepository] streams, so the lists update as
/// soon as scores arrive. [currentUid] is the signed-in player, whose row
/// is highlighted; null for guests and signed-out players.
class LeaderboardViewModel extends ChangeNotifier {
  LeaderboardViewModel({
    required this.repository,
    this.currentUid,
    DateTime? now,
    this.limit = 50,
  }) : weekId = isoWeekId(now ?? DateTime.now()) {
    _listen(LeaderboardTab.global);
    _listen(LeaderboardTab.weekly);
  }

  final LeaderboardRepository repository;
  final String? currentUid;
  final int limit;

  /// The ISO week the weekly tab shows, for example `2026-W50`.
  final String weekId;

  /// The week number from [weekId], for the tab title.
  int get weekNumber => int.parse(weekId.split('-W').last);

  final Map<LeaderboardTab, LeaderboardState> _states = {
    for (final tab in LeaderboardTab.values)
      tab: const LeaderboardState.loading(),
  };
  final Map<LeaderboardTab, StreamSubscription<List<LeaderboardEntry>>>
  _subscriptions = {};
  bool _disposed = false;

  LeaderboardState stateOf(LeaderboardTab tab) => _states[tab]!;

  bool isCurrentPlayer(LeaderboardEntry entry) =>
      currentUid != null && entry.uid == currentUid;

  /// The current player's row in [tab], or null if they are not ranked.
  LeaderboardEntry? currentPlayerEntry(LeaderboardTab tab) {
    for (final entry in stateOf(tab).entries) {
      if (isCurrentPlayer(entry)) return entry;
    }
    return null;
  }

  /// Subscribes to [tab] again after an error.
  void retry(LeaderboardTab tab) => _listen(tab);

  void _listen(LeaderboardTab tab) {
    unawaited(_subscriptions.remove(tab)?.cancel());
    _set(tab, const LeaderboardState.loading());
    final stream = switch (tab) {
      LeaderboardTab.global => repository.watchGlobal(limit: limit),
      LeaderboardTab.weekly => repository.watchWeekly(weekId, limit: limit),
    };
    _subscriptions[tab] = stream.listen(
      (entries) => _set(tab, LeaderboardState.loaded(entries)),
      onError: (Object error) => _set(
        tab,
        LeaderboardState.failed(AppException.fromError(error).message),
      ),
    );
  }

  void _set(LeaderboardTab tab, LeaderboardState state) {
    if (_disposed) return;
    _states[tab] = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions.values) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.dispose();
  }
}
