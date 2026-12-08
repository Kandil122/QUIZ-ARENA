/// Owner: Member C. Schema version 1 (C-05, #38).
///
/// The SQL is copied from docs/database/schema.md, section 5. One statement
/// per entry because `Database.execute` runs a single statement. Never edit a
/// released migration: add `migration_v2.dart` and register it in
/// [AppDatabase.migrations] instead.
library;

/// Creates the 8 local tables in parent-before-child order.
const List<String> migrationV1Tables = <String>[
  // 1. players
  '''
CREATE TABLE players (
  id          TEXT    PRIMARY KEY,
  nickname    TEXT    NOT NULL,
  is_guest    INTEGER NOT NULL DEFAULT 0 CHECK (is_guest IN (0, 1)),
  created_at  INTEGER NOT NULL
)''',
  // 2. categories
  '''
CREATE TABLE categories (
  id              INTEGER PRIMARY KEY,
  name            TEXT    NOT NULL,
  question_count  INTEGER,
  updated_at      INTEGER NOT NULL
)''',
  // 3. cached_questions
  '''
CREATE TABLE cached_questions (
  id             TEXT    PRIMARY KEY,
  category_id    INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
  difficulty     TEXT    NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
  question_text  TEXT    NOT NULL,
  option_0       TEXT    NOT NULL,
  option_1       TEXT    NOT NULL,
  option_2       TEXT    NOT NULL,
  option_3       TEXT    NOT NULL,
  correct_index  INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
  used           INTEGER NOT NULL DEFAULT 0 CHECK (used IN (0, 1)),
  last_used_at   INTEGER,
  fetched_at     INTEGER NOT NULL
)''',
  // 4. question_packs
  '''
CREATE TABLE question_packs (
  id           TEXT    PRIMARY KEY,
  title        TEXT    NOT NULL,
  description  TEXT    NOT NULL DEFAULT '',
  author_uid   TEXT    NOT NULL,
  share_code   TEXT    UNIQUE,
  is_imported  INTEGER NOT NULL DEFAULT 0 CHECK (is_imported IN (0, 1)),
  created_at   INTEGER NOT NULL,
  updated_at   INTEGER NOT NULL
)''',
  // 5. pack_questions
  '''
CREATE TABLE pack_questions (
  id             TEXT    PRIMARY KEY,
  pack_id        TEXT    NOT NULL REFERENCES question_packs(id) ON DELETE CASCADE,
  position       INTEGER NOT NULL CHECK (position >= 0),
  question_text  TEXT    NOT NULL,
  option_0       TEXT    NOT NULL,
  option_1       TEXT    NOT NULL,
  option_2       TEXT    NOT NULL,
  option_3       TEXT    NOT NULL,
  correct_index  INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
  UNIQUE (pack_id, position)
)''',
  // 6. matches
  '''
CREATE TABLE matches (
  id               TEXT    PRIMARY KEY,
  player_id        TEXT    NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  mode             TEXT    NOT NULL CHECK (mode IN ('solo', 'passAndPlay', 'challenge', 'pack', 'daily')),
  category_id      INTEGER REFERENCES categories(id) ON DELETE SET NULL,
  difficulty       TEXT    CHECK (difficulty IN ('easy', 'medium', 'hard')),
  pack_id          TEXT    REFERENCES question_packs(id) ON DELETE SET NULL,
  challenge_id     TEXT,
  total_questions  INTEGER NOT NULL CHECK (total_questions > 0),
  points           INTEGER NOT NULL DEFAULT 0,
  correct_count    INTEGER NOT NULL DEFAULT 0,
  started_at       INTEGER NOT NULL,
  finished_at      INTEGER NOT NULL,
  CHECK (finished_at >= started_at)
)''',
  // 7. match_answers
  '''
CREATE TABLE match_answers (
  id                INTEGER PRIMARY KEY AUTOINCREMENT,
  match_id          TEXT    NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  player_id         TEXT    NOT NULL REFERENCES players(id),
  question_index    INTEGER NOT NULL CHECK (question_index >= 0),
  question_id       TEXT    NOT NULL,
  question_source   TEXT    NOT NULL CHECK (question_source IN ('api', 'pack')),
  question_text     TEXT    NOT NULL,
  option_0          TEXT    NOT NULL,
  option_1          TEXT    NOT NULL,
  option_2          TEXT    NOT NULL,
  option_3          TEXT    NOT NULL,
  correct_index     INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
  chosen_index      INTEGER CHECK (chosen_index BETWEEN 0 AND 3),
  is_correct        INTEGER NOT NULL CHECK (is_correct IN (0, 1)),
  time_taken_ms     INTEGER NOT NULL CHECK (time_taken_ms >= 0),
  used_fifty_fifty  INTEGER NOT NULL DEFAULT 0 CHECK (used_fifty_fifty IN (0, 1)),
  skipped           INTEGER NOT NULL DEFAULT 0 CHECK (skipped IN (0, 1)),
  points            INTEGER NOT NULL DEFAULT 0,
  UNIQUE (match_id, player_id, question_index)
)''',
  // 8. pending_scores
  '''
CREATE TABLE pending_scores (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  score_id         TEXT    NOT NULL,
  match_id         TEXT    REFERENCES matches(id) ON DELETE SET NULL,
  uid              TEXT    NOT NULL REFERENCES players(id),
  nickname         TEXT    NOT NULL,
  mode             TEXT    NOT NULL CHECK (mode IN ('solo', 'challenge', 'daily')),
  category_id      INTEGER,
  difficulty       TEXT    CHECK (difficulty IN ('easy', 'medium', 'hard')),
  points           INTEGER NOT NULL,
  correct          INTEGER NOT NULL CHECK (correct >= 0),
  total            INTEGER NOT NULL CHECK (total > 0),
  week_id          TEXT    NOT NULL,
  created_at       INTEGER NOT NULL,
  attempts         INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  status           TEXT    NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'uploaded', 'failed')),
  last_attempt_at  INTEGER,
  last_error       TEXT
)''',
];

/// Explicit indexes from schema.md section 6. PKs and UNIQUE constraints add
/// their own implicit indexes.
const List<String> migrationV1Indexes = <String>[
  'CREATE INDEX idx_cached_questions_category_used ON cached_questions (category_id, used)',
  'CREATE INDEX idx_match_answers_match_id ON match_answers (match_id)',
  'CREATE INDEX idx_match_answers_player_id ON match_answers (player_id)',
  'CREATE INDEX idx_matches_player_finished ON matches (player_id, finished_at)',
  'CREATE INDEX idx_matches_category_id ON matches (category_id)',
  'CREATE INDEX idx_matches_pack_id ON matches (pack_id)',
  'CREATE INDEX idx_pending_scores_status ON pending_scores (status)',
  'CREATE UNIQUE INDEX ux_pending_scores_score_id ON pending_scores (score_id)',
  'CREATE INDEX idx_pending_scores_match_id ON pending_scores (match_id)',
  'CREATE INDEX idx_pending_scores_uid ON pending_scores (uid)',
];

/// All statements of migration v1, tables first.
const List<String> migrationV1 = <String>[
  ...migrationV1Tables,
  ...migrationV1Indexes,
];
