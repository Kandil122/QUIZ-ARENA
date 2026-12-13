import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/repositories/pending_score_queue.dart';

/// Flushes the [PendingScoreQueue] when it makes sense (C-11, #44 and
/// #115). Owner: Member C.
///
/// Triggers:
/// * **App start:** [start] subscribes to the connectivity stream; its first
///   `true` (the current state, emitted first by A's `ConnectivityService`)
///   flushes once.
/// * **Reconnect:** every change from offline to online flushes.
/// * **After a match:** call [onMatchSaved] once the match (and its pending
///   score or challenge attempt) is stored.
///
/// Only one flush runs at a time. A trigger that comes while one is running
/// does not start a second flush; it makes the running one go round once
/// more when it ends, so a row queued meanwhile is not left behind.
class SyncService {
  SyncService({
    required PendingScoreQueue queue,
    required Stream<bool> connectivity,
  }) : _queue = queue, // ignore: prefer_initializing_formals
       _connectivity = connectivity; // ignore: prefer_initializing_formals

  final PendingScoreQueue _queue;
  final Stream<bool> _connectivity;

  StreamSubscription<bool>? _subscription;

  /// Last known state; null until the connectivity stream emits.
  bool? _online;
  Future<int>? _running;
  bool _again = false;

  /// Whether a flush is running now.
  bool get isSyncing => _running != null;

  /// Starts listening for connectivity. Calling it again does nothing.
  void start() {
    _subscription ??= _connectivity.listen(
      _onConnectivity,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('SyncService: connectivity error $error');
      },
    );
  }

  /// Call after a match is saved. Flushes unless the device is known to be
  /// offline; the row then waits for the reconnect.
  Future<int> onMatchSaved() => syncNow();

  /// Flushes now unless the device is known to be offline. Returns how many
  /// rows this call (and the rounds it joined) uploaded.
  Future<int> syncNow() {
    if (_online == false) return Future<int>.value(0);
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final run = _loop().whenComplete(() => _running = null);
    _running = run;
    return run;
  }

  Future<int> _loop() async {
    var total = 0;
    do {
      _again = false;
      if (_online == false) break;
      try {
        total += await _queue.flush();
      } on Object catch (error) {
        // Storage errors: keep the rows; the next trigger tries again.
        debugPrint('SyncService: flush failed $error');
        break;
      }
    } while (_again);
    return total;
  }

  void _onConnectivity(bool online) {
    final wasOnline = _online;
    _online = online;
    if (online && wasOnline != true) unawaited(syncNow());
  }

  /// Stops listening. A flush in progress still finishes.
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
