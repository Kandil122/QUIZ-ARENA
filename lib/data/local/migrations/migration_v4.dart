/// Owner: Member C. Schema version 4 (C-16, #123).
///
/// Adds `daily_challenges`: the local copy of each day's shared question
/// set from Firestore `daily/{date}`, so the daily challenge plays offline
/// once it was loaded. `questions` is a JSON array of `QuestionCopy` maps
/// (the same shape as in Firestore). Only the last few days are kept.
/// See docs/database/schema.md, sections 3.9 and 5.3.
library;

/// Statements of migration v4, run after v3.
const List<String> migrationV4 = <String>[
  '''
CREATE TABLE daily_challenges (
  date        TEXT    PRIMARY KEY CHECK (date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  questions   TEXT    NOT NULL,
  created_by  TEXT    NOT NULL,
  saved_at    INTEGER NOT NULL
)''',
];
