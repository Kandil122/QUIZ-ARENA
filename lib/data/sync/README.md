# lib/data/sync/

**Owner:** C (C-11, #44)

Uploads everything made offline, exactly once.

| File | What it does |
|---|---|
| `pending_score_queue_impl.dart` | `PendingScoreQueueImpl(AppDatabase, uploader:)`: the `pending_scores` queue for scores **and** challenge attempts, oldest first, `attempts` counted per row, pending-count stream for the Home badge (A-12). |
| `pending_uploader.dart` | `RemotePendingUploader(leaderboards:, challenges:)` sends a row to D's `submitScore` or `submitAttempt` (both idempotent). `classifyUploadFailure` decides retry later / skip / reject. |
| `sync_service.dart` | `SyncService(queue:, connectivity:)` flushes on app start, on every reconnect and after a match (`onMatchSaved`). One flush at a time. |

Wiring for the real DI (A-13):

```dart
final queue = PendingScoreQueueImpl(
  AppDatabase.instance,
  uploader: RemotePendingUploader(
    leaderboards: context.read<LeaderboardRepository>(),
    challenges: context.read<ChallengeRepository>(),
  ).call,
);
final sync = SyncService(
  queue: queue,
  connectivity: context.read<ConnectivityService>().onConnectivityChanged,
)..start();
final matches = MatchRepositoryImpl(
  AppDatabase.instance,
  onPendingScoreSaved: (_) {
    queue.refreshCount();
    sync.onMatchSaved();
  },
);
```

A challenge finished offline (B-14): `queue.enqueue(PendingScore.challengeAttempt(...))`, then `sync.onMatchSaved()`.
