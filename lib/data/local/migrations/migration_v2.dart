/// Owner: Member C. Schema version 2 (C-11, #44).
///
/// One queue for everything made offline: `pending_scores` gets a `kind`
/// (`score` or `challenge_attempt`) and a JSON `payload` for the fields a
/// kind needs beyond the shared columns. Rows from version 1 become
/// `kind = 'score'` with no payload. See docs/database/schema.md, 3.8.
library;

/// Statements of migration v2, run after v1 on a fresh install and alone on
/// an upgrade from version 1.
const List<String> migrationV2 = <String>[
  "ALTER TABLE pending_scores ADD COLUMN kind TEXT NOT NULL DEFAULT 'score' "
      "CHECK (kind IN ('score', 'challenge_attempt'))",
  'ALTER TABLE pending_scores ADD COLUMN payload TEXT',
];
