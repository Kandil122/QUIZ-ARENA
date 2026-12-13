import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/data/sync/sync_service.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';

PendingScore score(String id, int minute) => PendingScore(
  scoreId: id,
  uid: 'u1',
  nickname: 'Moaz',
  mode: GameMode.solo,
  points: 10,
  correct: 1,
  total: 1,
  weekId: '2026-W50',
  createdAt: DateTime.utc(2026, 12, 13, 10, minute),
);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late StreamController<bool> network;
  late Set<String> remote;
  late bool reachable;
  late FakePendingScoreQueue queue;
  late SyncService sync;

  setUp(() {
    network = StreamController<bool>.broadcast();
    remote = <String>{};
    reachable = true;
    queue = FakePendingScoreQueue(
      uploader: (item) async {
        if (!reachable) throw const Network();
        remote.add(item.scoreId);
      },
    );
    sync = SyncService(queue: queue, connectivity: network.stream);
  });

  tearDown(() async {
    await sync.dispose();
    await network.close();
    await queue.dispose();
  });

  test('app start: the first online status flushes', () async {
    await queue.enqueue(score('s1', 1));
    sync.start();

    network.add(true);
    await settle();

    expect(remote, {'s1'});
  });

  test('starting offline uploads nothing until the reconnect', () async {
    await queue.enqueue(score('s1', 1));
    reachable = false;
    sync.start();
    network.add(false);
    await settle();
    expect(await sync.onMatchSaved(), 0, reason: 'known to be offline');
    expect(queue.all.single.attempts, 0);

    reachable = true;
    network.add(true);
    await settle();

    expect(remote, {'s1'});
    expect(await queue.pending(), isEmpty);
  });

  test('reconnect flushes each time the device comes back', () async {
    sync.start();
    network.add(true);
    await settle();

    network.add(false);
    reachable = false;
    await queue.enqueue(score('s1', 1));
    await settle();
    expect(remote, isEmpty);

    reachable = true;
    network.add(true);
    await settle();
    expect(remote, {'s1'});

    network.add(true); // no change: no extra flush
    await settle();
    expect(queue.all.single.attempts, 1);
  });

  test('after a match: onMatchSaved flushes the new row', () async {
    sync.start();
    network.add(true);
    await settle();

    await queue.enqueue(score('s1', 1));
    expect(await sync.onMatchSaved(), 1);
    expect(remote, {'s1'});
  });

  test('only one flush runs at a time; a trigger meanwhile runs once more '
      'after it', () async {
    final gate = Completer<void>();
    var running = 0;
    var maxRunning = 0;
    final uploads = <String>[];
    final slowQueue = FakePendingScoreQueue(
      uploader: (item) async {
        running++;
        maxRunning = running > maxRunning ? running : maxRunning;
        if (item.scoreId == 's1') await gate.future;
        uploads.add(item.scoreId);
        running--;
      },
    );
    addTearDown(slowQueue.dispose);
    final slowSync = SyncService(
      queue: slowQueue,
      connectivity: const Stream<bool>.empty(),
    );

    await slowQueue.enqueue(score('s1', 1));
    final first = slowSync.syncNow();
    await settle();
    expect(slowSync.isSyncing, isTrue);

    // Queued while s1 is uploading, then two more triggers.
    await slowQueue.enqueue(score('s2', 2));
    final second = slowSync.onMatchSaved();
    final third = slowSync.syncNow();
    gate.complete();

    expect(await Future.wait([first, second, third]), [2, 2, 2]);
    expect(uploads, ['s1', 's2']);
    expect(maxRunning, 1);
    expect(slowSync.isSyncing, isFalse);
  });
}
