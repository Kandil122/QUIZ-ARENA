/// Owner: Member C. Schema version 3 (C-14, #46).
///
/// Replaces `idx_match_answers_player_id` with a covering index for the
/// Profile statistics. Accuracy per category and average answer time read
/// only these columns, so SQLite answers them from the index and never
/// loads the question snapshots stored in each `match_answers` row. The new
/// index starts with `player_id`, so it still serves the foreign key check
/// on `players`. See docs/database/schema.md, sections 5.2 and 6.
library;

/// Statements of migration v3, run after v2.
const List<String> migrationV3 = <String>[
  'CREATE INDEX idx_match_answers_player_stats ON match_answers '
      '(player_id, skipped, match_id, is_correct, time_taken_ms)',
  'DROP INDEX idx_match_answers_player_id',
];
