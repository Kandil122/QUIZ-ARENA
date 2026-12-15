# QuizArena local database schema (C-01)

**Owner:** Member C (Local Data & Offline) · **Milestone:** MS1 · **Issue:** #34
**Engine:** SQLite via `sqflite_sqlcipher` (encrypted in C-10), `sqflite_common_ffi` in-memory for tests
**Schema version:** 4 (`PRAGMA user_version = 4`; v2 C-11, v3 C-14, v4 C-16)

This document is the contract for the 9 local tables (8 from v1, `daily_challenges` from v4), their relations and indexes, and the field lists of the local models in `lib/domain/models/`. C-05 creates the database from the SQL in section 5; C-06/C-07 build the DAOs on top of it.

![ERD](erd.png)

## 1. Conventions

| Topic | Rule |
|---|---|
| Names | `snake_case` tables (plural) and columns; Dart models use `camelCase` and map in `fromMap`/`toMap`. |
| Ids | App-generated ids are UUID v4 strings (`TEXT`). OpenTDB category ids stay `INTEGER`. Cached question ids are the stable hash of text + category from A's `Question`. |
| Timestamps | `INTEGER`, milliseconds since epoch, UTC (`DateTime.millisecondsSinceEpoch`). |
| Booleans | `INTEGER` 0/1 with a `CHECK`. |
| Enums | `TEXT` with a `CHECK` list, matching the Dart enum `name` (`solo`, `passAndPlay`, ...). |
| Options | Always 4 answer options stored as `option_0`..`option_3`, plus `correct_index` 0..3. Text is stored **already decoded** (A decodes url3986 before caching). |
| Foreign keys | Enforced: the DB is opened with `PRAGMA foreign_keys = ON` on every connection (`onConfigure`). |

## 2. ERD (Mermaid source)

`erd.png` is rendered from this diagram. To re-render: `npx -p @mermaid-js/mermaid-cli mmdc -i erd.mmd -o erd.png -b white -s 2` (the same source is in `erd.mmd`).

```mermaid
erDiagram
    players {
        TEXT id PK "Firebase uid or local uuid"
        TEXT nickname
        INTEGER is_guest "0 or 1"
        INTEGER created_at "epoch ms"
    }
    categories {
        INTEGER id PK "OpenTDB category id"
        TEXT name
        INTEGER question_count "nullable"
        INTEGER updated_at
    }
    cached_questions {
        TEXT id PK "hash of text + category"
        INTEGER category_id FK
        TEXT difficulty
        TEXT question_text
        TEXT option_0
        TEXT option_1
        TEXT option_2
        TEXT option_3
        INTEGER correct_index "0..3"
        INTEGER used "0 or 1"
        INTEGER last_used_at "nullable"
        INTEGER fetched_at
    }
    question_packs {
        TEXT id PK "uuid"
        TEXT title
        TEXT description
        TEXT author_uid
        TEXT share_code UK "nullable"
        INTEGER is_imported "0 or 1"
        INTEGER created_at
        INTEGER updated_at
    }
    pack_questions {
        TEXT id PK "uuid"
        TEXT pack_id FK
        INTEGER position "UK with pack_id"
        TEXT question_text
        TEXT option_0
        TEXT option_1
        TEXT option_2
        TEXT option_3
        INTEGER correct_index "0..3"
    }
    matches {
        TEXT id PK "uuid"
        TEXT player_id FK "device owner"
        TEXT mode "solo, passAndPlay, challenge, pack, daily"
        INTEGER category_id FK "nullable"
        TEXT difficulty "nullable"
        TEXT pack_id FK "nullable"
        TEXT challenge_id "nullable, Firestore id"
        INTEGER total_questions
        INTEGER points
        INTEGER correct_count
        INTEGER started_at
        INTEGER finished_at
    }
    match_answers {
        INTEGER id PK "autoincrement"
        TEXT match_id FK
        TEXT player_id FK
        INTEGER question_index
        TEXT question_id "cached or pack question id"
        TEXT question_source "api or pack"
        TEXT question_text "snapshot"
        TEXT option_0
        TEXT option_1
        TEXT option_2
        TEXT option_3
        INTEGER correct_index
        INTEGER chosen_index "nullable"
        INTEGER is_correct
        INTEGER time_taken_ms
        INTEGER used_fifty_fifty
        INTEGER skipped
        INTEGER points
    }
    pending_scores {
        INTEGER id PK "autoincrement"
        TEXT score_id UK "uuid, made once"
        TEXT match_id FK "nullable"
        TEXT uid FK
        TEXT nickname
        TEXT mode "solo, challenge, daily"
        INTEGER category_id "nullable"
        TEXT difficulty "nullable"
        INTEGER points
        INTEGER correct
        INTEGER total
        TEXT week_id "e.g. 2026-W50"
        INTEGER created_at
        INTEGER attempts
        TEXT status "pending, uploaded, failed"
        INTEGER last_attempt_at "nullable"
        TEXT last_error "nullable"
        TEXT kind "v2: score, challenge_attempt"
        TEXT payload "v2: JSON, nullable"
    }

    categories ||--o{ cached_questions : "caches (CASCADE)"
    categories |o--o{ matches : "played in (SET NULL)"
    question_packs ||--o{ pack_questions : "contains (CASCADE)"
    question_packs |o--o{ matches : "played as (SET NULL)"
    players ||--o{ matches : "owns (CASCADE)"
    players ||--o{ match_answers : "answers"
    matches ||--o{ match_answers : "has (CASCADE)"
    matches |o--o| pending_scores : "queues (SET NULL)"
    players ||--o{ pending_scores : "uploads as"
```

## 3. Tables

### 3.1 `players`
Local identities. The device owner's row uses their **Firebase uid** (registered or anonymous guest) as `id`; pass-and-play players get a local UUID with `is_guest = 1`.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | TEXT | no | | **PK**. Firebase uid or local UUID |
| nickname | TEXT | no | | 3–15 chars for registered users (D's validator); any name for pass-and-play |
| is_guest | INTEGER | no | 0 | 1 = anonymous auth or local pass-and-play player |
| created_at | INTEGER | no | | epoch ms |

### 3.2 `categories`
OpenTDB categories cached for offline setup.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | INTEGER | no | | **PK**. OpenTDB category id |
| name | TEXT | no | | |
| question_count | INTEGER | yes | | from `api_count.php`, optional |
| updated_at | INTEGER | no | | last refresh, for cache staleness |

### 3.3 `cached_questions`
API questions cached for offline play and the no-repeat rule.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | TEXT | no | | **PK**. Stable hash of text + category (same as `Question.id`) |
| category_id | INTEGER | no | | **FK** → `categories.id` ON DELETE CASCADE |
| difficulty | TEXT | no | | `easy` / `medium` / `hard` |
| question_text | TEXT | no | | decoded |
| option_0 .. option_3 | TEXT | no | | options in the order shuffled once by A |
| correct_index | INTEGER | no | | 0..3 |
| used | INTEGER | no | 0 | no-repeat flag; reset per category when exhausted |
| last_used_at | INTEGER | yes | | when it was last served |
| fetched_at | INTEGER | no | | when it was cached |

Upserts use `INSERT ... ON CONFLICT(id) DO UPDATE` on the content columns only, so re-fetching a question never clears its `used` flag.

### 3.4 `question_packs`
Custom packs, created locally or imported by share code.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | TEXT | no | | **PK**. UUID |
| title | TEXT | no | | |
| description | TEXT | no | `''` | |
| author_uid | TEXT | no | | Firebase uid of the author (no FK: imported packs come from other users) |
| share_code | TEXT | yes | | **UNIQUE**. Set after `share()` or on import |
| is_imported | INTEGER | no | 0 | 1 = downloaded by code |
| created_at | INTEGER | no | | |
| updated_at | INTEGER | no | | |

### 3.5 `pack_questions`

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | TEXT | no | | **PK**. UUID (used as `Question.id` with `source = pack`) |
| pack_id | TEXT | no | | **FK** → `question_packs.id` ON DELETE CASCADE |
| position | INTEGER | no | | order in the pack; **UNIQUE (pack_id, position)** |
| question_text | TEXT | no | | |
| option_0 .. option_3 | TEXT | no | | must be 4 different non-empty values (C-12 validator) |
| correct_index | INTEGER | no | | 0..3 |

### 3.6 `matches`
One row per finished game, saved in one transaction with its answers and pending score (C-08).

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | TEXT | no | | **PK**. UUID |
| player_id | TEXT | no | | **FK** → `players.id` ON DELETE CASCADE. The device owner; history is listed by this column |
| mode | TEXT | no | | `solo` / `passAndPlay` / `challenge` / `pack` / `daily` (Home daily challenge) |
| category_id | INTEGER | yes | | **FK** → `categories.id` ON DELETE SET NULL. Null for "any category" and pack games |
| difficulty | TEXT | yes | | null = any |
| pack_id | TEXT | yes | | **FK** → `question_packs.id` ON DELETE SET NULL. Set when `mode = pack` |
| challenge_id | TEXT | yes | | Firestore challenge id (remote, no FK) |
| total_questions | INTEGER | no | | > 0 |
| points | INTEGER | no | 0 | owner's final score (denormalised for the history list) |
| correct_count | INTEGER | no | 0 | owner's correct answers |
| started_at | INTEGER | no | | |
| finished_at | INTEGER | no | | ≥ `started_at` |

Per-player scores for pass-and-play are not stored twice: they are `SUM(points)` / `SUM(is_correct)` over `match_answers` grouped by `player_id`, which uses `idx_match_answers_match_id`.

### 3.7 `match_answers`
One row per question per player. The question is **snapshotted** (text, options, correct index) so Results & Review and history still work after the cache category is reset or a pack is deleted.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | INTEGER | no | auto | **PK** AUTOINCREMENT |
| match_id | TEXT | no | | **FK** → `matches.id` **ON DELETE CASCADE** |
| player_id | TEXT | no | | **FK** → `players.id` |
| question_index | INTEGER | no | | 0-based position in the match; **UNIQUE (match_id, player_id, question_index)** |
| question_id | TEXT | no | | `cached_questions.id` or `pack_questions.id` (no FK, see 4.2) |
| question_source | TEXT | no | | `api` / `pack` |
| question_text | TEXT | no | | snapshot |
| option_0 .. option_3 | TEXT | no | | snapshot (after shuffle) |
| correct_index | INTEGER | no | | 0..3 |
| chosen_index | INTEGER | yes | | null when skipped or timed out |
| is_correct | INTEGER | no | | 0/1 |
| time_taken_ms | INTEGER | no | | ≥ 0 |
| used_fifty_fifty | INTEGER | no | 0 | 0/1 |
| skipped | INTEGER | no | 0 | 0/1 |
| points | INTEGER | no | 0 | `ScoreBreakdown.total` for this answer (base + time bonus + streak bonus) |

### 3.8 `pending_scores`
The offline upload queue. `score_id` is created **once** at match end; Firestore writes `scores/{scoreId}` in a transaction, so a retried upload is counted once (workflow 5.4).

Since schema v2 (C-11) one queue carries two kinds of row:
* `kind = 'score'`: a finished game, uploaded with D's `submitScore` (idempotent on `score_id`).
* `kind = 'challenge_attempt'`: a friend challenge finished offline. `score_id` holds the **attemptId** (created once at finish), `mode` is `challenge` and `payload` is `{"challengeId": "...", "timeTakenMs": 12345}`. Uploaded with D's `submitAttempt`, which accepts the same attemptId again as a retry and refuses a different one.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| id | INTEGER | no | auto | **PK** AUTOINCREMENT (also gives FIFO flush order) |
| score_id | TEXT | no | | UUID, **UNIQUE**. Idempotency key sent to Firestore |
| match_id | TEXT | yes | | **FK** → `matches.id` ON DELETE SET NULL. Deleting history never drops an unsent score |
| uid | TEXT | no | | **FK** → `players.id`. Registered user's Firebase uid (guests never enqueue) |
| nickname | TEXT | no | | copied into `scores/{scoreId}` (docs/FIRESTORE.md) |
| mode | TEXT | no | | `solo` / `challenge` / `daily` only: pass-and-play and pack games are never uploaded |
| category_id | INTEGER | yes | | copied from the match (no FK, the queue must outlive the cache) |
| difficulty | TEXT | yes | | copied from the match |
| points | INTEGER | no | | |
| correct | INTEGER | no | | |
| total | INTEGER | no | | > 0 |
| week_id | TEXT | no | | ISO week from the shared util, e.g. `2026-W50` |
| created_at | INTEGER | no | | |
| attempts | INTEGER | no | 0 | incremented on every upload try |
| status | TEXT | no | `pending` | `pending` / `uploaded` / `failed` |
| last_attempt_at | INTEGER | yes | | |
| last_error | TEXT | yes | | last `AppException.message`, for debugging. `Rejected: ...` when the server refused a challenge attempt for good (status is then `uploaded`) |
| kind | TEXT | no | `score` | v2. `score` / `challenge_attempt` |
| payload | TEXT | yes | | v2. JSON with the fields a kind needs beyond the shared columns; null for a score |

### 3.9 `daily_challenges`
Since schema v4 (C-16, #123). The local copy of each day's shared daily challenge from Firestore `daily/{yyyy-MM-dd}` (docs/FIRESTORE.md, 2.8), so the set plays offline once it was loaded and a second open costs no Firestore read. A day's set never changes, so a row is written once (`ON CONFLICT(date) DO NOTHING`). Saving a new day removes sets more than 7 days older than it.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| date | TEXT | no | | **PK**. Local calendar day `yyyy-MM-dd` (`CHECK` with `GLOB`), same as the Firestore id |
| questions | TEXT | no | | JSON array of `QuestionCopy` maps, the same shape as in Firestore (already decoded, options in their shared order) |
| created_by | TEXT | no | | uid of the player who created the set (no FK: usually another player) |
| saved_at | INTEGER | no | | when this phone stored it |

"Played today" is not stored here: it is a `matches` row with `mode = 'daily'` whose `started_at` is in today's local day (`MatchDao.hasStartedBetween`). A finished daily game is saved and its score queued like any other game (`pending_scores.mode = 'daily'`).

## 4. Relations and foreign keys

### 4.1 Foreign keys

| Child column | Parent | On delete | Why |
|---|---|---|---|
| `cached_questions.category_id` | `categories.id` | CASCADE | a dropped category takes its cached questions with it |
| `pack_questions.pack_id` | `question_packs.id` | CASCADE | deleting a pack deletes its questions |
| `matches.player_id` | `players.id` | CASCADE | removing a local player removes their history |
| `matches.category_id` | `categories.id` | SET NULL | history survives a category refresh |
| `matches.pack_id` | `question_packs.id` | SET NULL | history survives pack deletion (answers are snapshotted) |
| `match_answers.match_id` | `matches.id` | **CASCADE** | answers never outlive their match |
| `match_answers.player_id` | `players.id` | NO ACTION | a player who still has answers cannot be removed by mistake |
| `pending_scores.match_id` | `matches.id` | SET NULL | an unsent score is never lost |
| `pending_scores.uid` | `players.id` | NO ACTION | the uploader must exist locally |

### 4.2 Deliberately not foreign keys
* `match_answers.question_id`: points to either `cached_questions` or `pack_questions` (polymorphic), and the row keeps a snapshot, so no FK is needed.
* `matches.challenge_id`, `question_packs.author_uid`: remote Firestore ids.

## 5. SQL (migration v1)

C-05 runs this in `onCreate` of `app_database` (one statement per `execute`). Tested on SQLite 3.53: all 8 tables create, cascades work, a duplicate `score_id` is rejected, and the queries in section 6 use the indexes.

```sql
PRAGMA foreign_keys = ON;

-- 1. players
CREATE TABLE players (
  id          TEXT    PRIMARY KEY,
  nickname    TEXT    NOT NULL,
  is_guest    INTEGER NOT NULL DEFAULT 0 CHECK (is_guest IN (0, 1)),
  created_at  INTEGER NOT NULL
);

-- 2. categories
CREATE TABLE categories (
  id              INTEGER PRIMARY KEY,
  name            TEXT    NOT NULL,
  question_count  INTEGER,
  updated_at      INTEGER NOT NULL
);

-- 3. cached_questions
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
);

-- 4. question_packs
CREATE TABLE question_packs (
  id           TEXT    PRIMARY KEY,
  title        TEXT    NOT NULL,
  description  TEXT    NOT NULL DEFAULT '',
  author_uid   TEXT    NOT NULL,
  share_code   TEXT    UNIQUE,
  is_imported  INTEGER NOT NULL DEFAULT 0 CHECK (is_imported IN (0, 1)),
  created_at   INTEGER NOT NULL,
  updated_at   INTEGER NOT NULL
);

-- 5. pack_questions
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
);

-- 6. matches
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
);

-- 7. match_answers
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
);

-- 8. pending_scores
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
);

-- Indexes
CREATE INDEX        idx_cached_questions_category_used ON cached_questions (category_id, used);
CREATE INDEX        idx_match_answers_match_id         ON match_answers (match_id);
CREATE INDEX        idx_match_answers_player_id        ON match_answers (player_id);
CREATE INDEX        idx_matches_player_finished        ON matches (player_id, finished_at);
CREATE INDEX        idx_matches_category_id            ON matches (category_id);
CREATE INDEX        idx_matches_pack_id                ON matches (pack_id);
CREATE INDEX        idx_pending_scores_status          ON pending_scores (status);
CREATE UNIQUE INDEX ux_pending_scores_score_id         ON pending_scores (score_id);
CREATE INDEX        idx_pending_scores_match_id        ON pending_scores (match_id);
CREATE INDEX        idx_pending_scores_uid             ON pending_scores (uid);

PRAGMA user_version = 1;
```

### 5.1 Migration v2 (C-11)
`lib/data/local/migrations/migration_v2.dart`. Runs after v1 on a fresh install and alone on an upgrade from v1; existing rows become `kind = 'score'`.

```sql
ALTER TABLE pending_scores ADD COLUMN kind TEXT NOT NULL DEFAULT 'score'
  CHECK (kind IN ('score', 'challenge_attempt'));
ALTER TABLE pending_scores ADD COLUMN payload TEXT;
PRAGMA user_version = 2;
```

### 5.2 Migration v3 (C-14)
`lib/data/local/migrations/migration_v3.dart`. Replaces the plain player index on `match_answers` with a covering index for the Profile statistics, so accuracy per category and average answer time are read from the index without loading the question snapshots in each row. The new index starts with `player_id`, so it still serves the foreign key check on `players`.

```sql
CREATE INDEX idx_match_answers_player_stats
  ON match_answers (player_id, skipped, match_id, is_correct, time_taken_ms);
DROP INDEX idx_match_answers_player_id;
PRAGMA user_version = 3;
```

### 5.3 Migration v4 (C-16)
`lib/data/local/migrations/migration_v4.dart`. Adds the local copy of the daily challenge. No existing table changes.

```sql
CREATE TABLE daily_challenges (
  date        TEXT    PRIMARY KEY CHECK (date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  questions   TEXT    NOT NULL,
  created_by  TEXT    NOT NULL,
  saved_at    INTEGER NOT NULL
);
PRAGMA user_version = 4;
```

## 6. Indexes and the queries they serve

| Index | Columns | Query it serves (owner) |
|---|---|---|
| `idx_cached_questions_category_used` | `cached_questions(category_id, used)` | `takeUnused`: `WHERE category_id = ? AND used = 0 LIMIT ?`, `countAvailable`, and the per-category reset (A-11, C-09) |
| `idx_match_answers_match_id` | `match_answers(match_id)` | `getMatchDetail`, Results & Review, per-player totals (B-05, C-08) |
| `idx_match_answers_player_stats` (v3, replaces `idx_match_answers_player_id`) | `match_answers(player_id, skipped, match_id, is_correct, time_taken_ms)` | covering index for `getAccuracyStats` (`WHERE player_id = ? AND skipped = 0`, joined to `matches` by PK) and `getAnswerTimeStats`, plus FK checks on player delete (C-14, D-16) |
| `idx_matches_player_finished` | `matches(player_id, finished_at)` | `getHistory(playerId, limit)`: `WHERE player_id = ? ORDER BY finished_at DESC LIMIT ?`; `getGamesPerWeek`: one covered range seek `player_id = ? AND finished_at >= ? AND finished_at < ?` per week; `hasStartedBetween` (daily played today) uses the `player_id` prefix (C-08, C-14, C-16) |
| `idx_matches_category_id`, `idx_matches_pack_id` | FK columns | `SET NULL` on category/pack delete without a full scan |
| `idx_pending_scores_status` | `pending_scores(status)` | `pending()`, `flush()`, `watchPendingCount()` (C-11, A-12 badge) |
| `ux_pending_scores_score_id` | **UNIQUE** `pending_scores(score_id)` | `markUploaded(scoreId)` and a hard guarantee that one match is queued once |
| `idx_pending_scores_match_id`, `idx_pending_scores_uid` | FK columns | `SET NULL` / FK checks |

Implicit indexes: every PK, `question_packs.share_code` (UNIQUE), `pack_questions(pack_id, position)` (UNIQUE, also serves loading a pack in order) and `match_answers(match_id, player_id, question_index)` (UNIQUE).

## 7. Local model field lists (Dart)

Models live in `lib/domain/models/`. Each has `fromMap`/`toMap` (DB) and, where it crosses the network, `fromJson`/`toJson`. Booleans map from 0/1, `DateTime` from epoch ms (UTC), enums by `name`.

**Enums:** `GameMode { solo, passAndPlay, challenge, pack, daily }` · `QuestionSource { api, pack }` · `PendingScoreStatus { pending, uploaded, failed }` · `PendingScoreKind { score, challengeAttempt }` (v2)

### `Player` (C) → `players`
| Field | Dart type | Column |
|---|---|---|
| id | `String` | id |
| nickname | `String` | nickname |
| isGuest | `bool` | is_guest |
| createdAt | `DateTime` | created_at |

### `Category` (A, stored by C) → `categories`
| Field | Dart type | Column |
|---|---|---|
| id | `int` | id |
| name | `String` | name |
| questionCount | `int?` | question_count |

`updated_at` is DAO-only.

### `Question` (A, cached by C) → `cached_questions` / `pack_questions`
| Field | Dart type | Column |
|---|---|---|
| id | `String` | id |
| categoryId | `int` | category_id (`0` for pack questions) |
| difficulty | `String` | difficulty (`''` for pack questions) |
| text | `String` | question_text |
| options | `List<String>` (length 4) | option_0..option_3 |
| correctIndex | `int` | correct_index |
| source | `QuestionSource` | `api` for cached, `pack` for pack questions |

`used`, `last_used_at` and `fetched_at` stay inside `QuestionCacheDao` and are not part of the model.

### `QuestionPack` (C) → `question_packs`
| Field | Dart type | Column |
|---|---|---|
| id | `String` | id |
| title | `String` | title |
| description | `String` | description |
| authorUid | `String` | author_uid |
| shareCode | `String?` | share_code |
| isImported | `bool` | is_imported |
| questions | `List<PackQuestion>` | rows of `pack_questions` ordered by position |
| createdAt | `DateTime` | created_at |
| updatedAt | `DateTime` | updated_at |

### `PackQuestion` (C) → `pack_questions`
| Field | Dart type | Column |
|---|---|---|
| id | `String` | id |
| packId | `String` | pack_id |
| position | `int` | position |
| text | `String` | question_text |
| options | `List<String>` (length 4) | option_0..option_3 |
| correctIndex | `int` | correct_index |

### `Match` (C) → `matches`
| Field | Dart type | Column |
|---|---|---|
| id | `String` | id |
| playerId | `String` | player_id |
| mode | `GameMode` | mode |
| categoryId | `int?` | category_id |
| difficulty | `String?` | difficulty (`easy` / `medium` / `hard`) |
| packId | `String?` | pack_id |
| challengeId | `String?` | challenge_id |
| totalQuestions | `int` | total_questions |
| points | `int` | points |
| correctCount | `int` | correct_count |
| startedAt | `DateTime` | started_at |
| finishedAt | `DateTime` | finished_at |
| players | `List<MatchPlayerScore>` | derived: `match_answers` grouped by player_id, joined to `players` |

`MatchPlayerScore` (read-only value object, not a table): `playerId` (`String`), `nickname` (`String`), `points` (`int`), `correct` (`int`).

### `MatchAnswer` (C) → `match_answers`
| Field | Dart type | Column |
|---|---|---|
| id | `int?` | id (null before insert) |
| matchId | `String` | match_id |
| playerId | `String` | player_id |
| questionIndex | `int` | question_index |
| questionId | `String` | question_id |
| questionSource | `QuestionSource` | question_source |
| questionText | `String` | question_text |
| options | `List<String>` (length 4) | option_0..option_3 |
| correctIndex | `int` | correct_index |
| chosenIndex | `int?` | chosen_index |
| isCorrect | `bool` | is_correct |
| timeTakenMs | `int` | time_taken_ms |
| usedFiftyFifty | `bool` | used_fifty_fifty |
| skipped | `bool` | skipped |
| points | `int` | points |

### `PendingScore` (C) → `pending_scores`
| Field | Dart type | Column |
|---|---|---|
| scoreId | `String` | score_id |
| matchId | `String?` | match_id |
| uid | `String` | uid |
| nickname | `String` | nickname |
| mode | `GameMode` | mode |
| categoryId | `int?` | category_id |
| difficulty | `String?` | difficulty |
| points | `int` | points |
| correct | `int` | correct |
| total | `int` | total |
| weekId | `String` | week_id |
| createdAt | `DateTime` | created_at |
| attempts | `int` | attempts |
| status | `PendingScoreStatus` | status |
| lastAttemptAt | `DateTime?` | last_attempt_at |
| lastError | `String?` | last_error |
| kind | `PendingScoreKind` | kind (`score` / `challenge_attempt`) |
| payload | `Map<String, Object?>` | payload (JSON text) |

`PendingScore.challengeAttempt(attemptId:, challengeId:, result:, weekId:)` builds an attempt row; `challengeId` and `toGameResult()` read it back for the upload.

`toJson()` gives the fields of D's `scores/{scoreId}` document (`scoreId`, `uid`, `nickname`, `matchId`, `mode`, `points`, `correct`, `total`, `categoryId`, `difficulty`, `weekId`, `playedAt` = `createdAt`); D adds the server `createdAt`.

## 8. Review checklist

- [ ] **A (cache):** `categories` and `cached_questions` columns, upsert keeps `used`, `Question` mapping
- [ ] **B (match_answers):** per-answer fields match `GameSession` / `ScoreBreakdown`, `question_index` per player in pass-and-play
- [ ] **D (pending_scores):** fields match the Firestore `scores/{scoreId}` document and `weekId` format
