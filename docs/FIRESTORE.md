# Firestore data model

**Owner:** Member D (Firebase & Social) · **Issue:** #49 (D-01) · **Status:** Contract v1. Changes need a `contract-change` PR approved by all 4 members.

Reviewers: **C** checks the score fields (`scores`, `weekly`), and **B** checks the question and result fields (`challenges`, `daily`).

This file is the agreed shape of all shared (cloud) data. Local data lives in SQLite (owned by C, see the ERD). Firestore only holds data that **other players must see**:

| Spec requirement (Option 2, Req. #2) | Collection(s) |
|---|---|
| Player profiles | `profiles`, `nicknames` |
| Global and weekly leaderboards | `profiles.totalPoints`, `scores`, `weekly/{weekId}/entries` |
| Friend challenges (storing the exact question set) | `challenges`, `challenges/{id}/attempts` |
| Shared question packs | `shared_packs` |
| Daily challenge (Home screen, C-16) | `daily` |

Match history, accuracy charts and the question cache stay **local** (SQLite), so they work offline and cost no Firestore reads.

---

## 1. Overview

```
profiles/{uid}                          one per registered player
nicknames/{nicknameLower}               reservation doc: makes nicknames unique
scores/{scoreId}                        one per uploaded game (idempotency record)
weekly/{weekId}/entries/{uid}           each player's best score of that ISO week
challenges/{challengeId}                a friend challenge with the full question set
challenges/{challengeId}/attempts/{uid} the challenged player's single attempt
shared_packs/{shareCode}                a custom pack shared by a 6-character code
daily/{yyyy-MM-dd}                      the daily challenge question set
```

Collection and path names are defined once in code in
`lib/data/remote/firebase/firestore_paths.dart`. Never type a path string anywhere else.

### Conventions

- **Field names** use `lowerCamelCase`, matching the Dart model fields.
- **Times:**
  - `createdAt` / `updatedAt` are Firestore `Timestamp`s, written with `FieldValue.serverTimestamp()` so a wrong phone clock can't change them.
  - A date that is a *calendar day* (`lastPlayedDate`, the `daily` id) is a `yyyy-MM-dd` string in the **device's local time zone**.
- **Week id:** ISO-8601 week of the local date, written `YYYY-Www`, for example `2026-W49`. It's computed by one shared util (D-11 #59). Note that the ISO year can differ from the calendar year near 1 January.
- **IDs created on the phone** (`scoreId`, `attemptId`, `challengeId`) are UUID v4 strings from the `uuid` package. They're created **once** and saved in SQLite before any upload, which is what makes retries safe.
- **Guests** (anonymous auth) have **no profile** and never write to `scores`, `weekly` or `challenges`. They can read leaderboards, import shared packs and play the daily challenge (the score isn't uploaded).
- **No personal data in Firestore:** the email stays in Firebase Auth only. Other players see only `nickname` and stats.

### Shared value types

These maps appear inside several documents. The Dart models are owned as listed in the team plan (section 3.4).

**`QuestionCopy`** is a full, self-contained copy of one question. It's used by `challenges`, `daily` and `shared_packs`, so a question set never depends on the API or on someone's local cache.

| Field | Type | Notes |
|---|---|---|
| `id` | string | Stable id (hash of text + category, same as the local `Question.id`) |
| `text` | string | **Already decoded** (no URL/base64 encoding) |
| `options` | array\<string\> (length 4) | Already shuffled once; every player sees the same order |
| `correctIndex` | number (0–3) | Index into `options` |
| `categoryId` | number \| null | null for custom-pack questions |
| `categoryName` | string \| null | |
| `difficulty` | string \| null | `easy` \| `medium` \| `hard`, or null for custom packs |

**`GameResult`** is one player's result in a challenge. `challenge_compare` (D-13) ranks by `points`, then `correct`, then lower `timeTakenMs`.

| Field | Type | Notes |
|---|---|---|
| `uid` | string | |
| `nickname` | string | Copied so lists need no extra read |
| `points` | number | Total including time and streak bonuses (B's `ScoreBreakdown.total`) |
| `correct` | number | Correct answers |
| `total` | number | Questions in the set |
| `timeTakenMs` | number | Sum of answer times |
| `completedAt` | timestamp | |

---

## 2. Collections

### 2.1 `profiles/{uid}`

Created once at registration (D-08), in the same transaction that reserves the nickname. The document id is the Firebase Auth `uid`.

| Field | Type | Written by | Notes |
|---|---|---|---|
| `uid` | string | registration | Same as the doc id |
| `nickname` | string | registration | As typed, 3–15 characters |
| `nicknameLower` | string | registration | `nickname.toLowerCase()`, the id of the `nicknames` doc |
| `createdAt` | timestamp | registration | |
| `totalPoints` | number | score transaction only | **Global leaderboard** sort key |
| `gamesPlayed` | number | score transaction only | |
| `totalCorrect` | number | score transaction only | |
| `totalAnswered` | number | score transaction only | Accuracy = totalCorrect / totalAnswered |
| `lastScoreAt` | timestamp | score transaction only | |
| `dailyStreak` | number | `recordPlayedToday` (D-18) | Days in a row with at least one finished game |
| `bestDailyStreak` | number | `recordPlayedToday` (D-18) | |
| `lastPlayedDate` | string `yyyy-MM-dd` | `recordPlayedToday` (D-18) | Local calendar day of the last finished game |

**Global leaderboard (D-10):** `profiles` ordered by `totalPoints` descending, limited to 50. This uses an automatic single-field index.

**Daily streak rule (D-18):** after each finished game:
- if `lastPlayedDate` is today, nothing changes;
- if it was yesterday, `dailyStreak + 1`;
- otherwise the streak resets to `1`.

Because playing twice on the same day changes nothing, retrying this update is safe.

### 2.2 `nicknames/{nicknameLower}`

A reservation document. It exists so that two players can never get the same nickname, even when registering at the same moment on two phones.

| Field | Type | Notes |
|---|---|---|
| `uid` | string | Owner of the nickname |
| `nickname` | string | Original spelling |
| `createdAt` | timestamp | |

- **Availability check:** "is `nicknames/{lower}` missing?" is one read, with no query and no index.
- **Challenge a friend by nickname (D-13):** read `nicknames/{lower}` to get the friend's `uid`.

### 2.3 `scores/{scoreId}`

One document per game that reached the leaderboard. It's the **idempotency record**: if it exists, that game has already been counted. The document id is the `scoreId` that C's `pending_scores` row created at match end.

| Field | Type | Notes |
|---|---|---|
| `scoreId` | string | Same as the doc id |
| `uid` | string | |
| `nickname` | string | |
| `matchId` | string | Local `matches.id`, for tracing |
| `mode` | string | `solo` \| `daily` \| `challenge` (see "What counts" below) |
| `points` | number | |
| `correct` | number | |
| `total` | number | |
| `categoryId` | number \| null | |
| `difficulty` | string \| null | |
| `weekId` | string | ISO week of the local date the game finished |
| `playedAt` | timestamp | When the game finished on the phone (client time) |
| `createdAt` | timestamp | Server time of the upload |

**What counts for leaderboards:** `solo`, `daily` and `challenge` games use API questions, so everyone competes on equal terms.
- **Pass-and-play** isn't uploaded (several people share one account on one phone).
- **Custom pack** games aren't uploaded either (the author knows the answers).

*B and C: please confirm this rule in your review.*

**Upload transaction `submitScore(pendingScore)` (D-10 + D-11)**, all in **one** Firestore transaction:

1. Read `scores/{scoreId}`. **If it exists, stop and return success**, because this retry was already counted.
2. Read `weekly/{weekId}/entries/{uid}`.
3. Create `scores/{scoreId}`.
4. Update `profiles/{uid}`: increment `totalPoints`, `gamesPlayed`, `totalCorrect` and `totalAnswered`, and set `lastScoreAt`.
5. If the entry from step 2 is missing, or `points > bestPoints`, write the weekly entry.

A transaction either applies every write or none. So a connection lost halfway can never count a score twice or count it only partly. This is the spec's conflict *"a score upload retried after a lost connection (must not count twice)"*.

### 2.4 `weekly/{weekId}/entries/{uid}`

Each registered player's **best** single-game score in that ISO week. The parent `weekly/{weekId}` document doesn't need to exist.

| Field | Type | Notes |
|---|---|---|
| `uid` | string | |
| `nickname` | string | |
| `bestPoints` | number | Weekly leaderboard sort key |
| `bestScoreId` | string | The `scores` doc that set it |
| `updatedAt` | timestamp | |

**Weekly leaderboard (D-10):** `weekly/{currentWeekId}/entries` ordered by `bestPoints` descending, limited to 50. This uses an automatic index.

The best-score check happens in step 5 of `submitScore`, so a lower score never overwrites a higher one. This is the spec's conflict *"keeping each player's best weekly score"*.

### 2.5 `challenges/{challengeId}`

Created by the **challenger** after finishing a game (Results screen → "Challenge a friend"). It stores the **exact question set**, so the friend answers identical questions in the identical option order.

| Field | Type | Notes |
|---|---|---|
| `challengeId` | string | UUID, same as the doc id |
| `fromUid` | string | Challenger |
| `fromNickname` | string | |
| `toUid` | string | Challenged friend |
| `toNickname` | string | |
| `questions` | array\<QuestionCopy\> | Full copies, 5–50 items |
| `categoryName` | string \| null | For display |
| `difficulty` | string \| null | |
| `fromResult` | GameResult | Challenger's result on these questions |
| `toResult` | GameResult \| null | Filled when the friend finishes |
| `status` | string | `pending` → `completed` |
| `createdAt` | timestamp | |
| `completedAt` | timestamp \| null | |

**Queries (D-12) and the notifications they drive (D-15):**
- **Incoming:** `where toUid == myUid, orderBy createdAt desc, limit 30`. A new `pending` document in this listener triggers the **"challenge received"** notification.
- **Sent:** `where fromUid == myUid, orderBy createdAt desc, limit 30`. A document changing to `completed` in this listener triggers the **"result ready"** notification.
- Each query needs a composite index; see section 4.

### 2.6 `challenges/{challengeId}/attempts/{uid}`

The challenged player's **one** attempt. The document id is the player's `uid`, so a second attempt document can't exist.

| Field | Type | Notes |
|---|---|---|
| `attemptId` | string | UUID created **once** when the game finishes (stored in C's queue) |
| `uid` | string | |
| `result` | GameResult | |
| `createdAt` | timestamp | |

**Submit transaction `submitAttempt(challengeId, attemptId, result)` (D-12)**:

1. Read `attempts/{uid}`.
   - It exists with the **same** `attemptId`: this is a retry of an upload that already worked, so **return success** (C-11 #44).
   - It exists with a **different** `attemptId`: this is a second attempt, so **throw `ConflictException`**.
2. Create `attempts/{uid}`.
3. Update the challenge: `toResult = result`, `status = completed`, `completedAt = serverTimestamp`.

The app also marks the challenge as attempted in SQLite **before** play starts. A player who quits halfway therefore can't restart and try again. This is the spec's conflict *"a player attempting the same challenge more than once (only the first completed attempt counts)"*.

### 2.7 `shared_packs/{shareCode}`

A snapshot of a custom pack that anyone with the code can import (D-14, C-13). The document id **is** the share code.

| Field | Type | Notes |
|---|---|---|
| `shareCode` | string | 6 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (no 0/O or 1/I/L) |
| `title` | string | |
| `description` | string | |
| `authorUid` | string | |
| `authorNickname` | string | |
| `questions` | array\<QuestionCopy\> | `categoryId`, `categoryName` and `difficulty` are null |
| `questionCount` | number | |
| `createdAt` | timestamp | |

- **Upload:** generate a code, then create the doc in a transaction **only if it's missing**. On a collision, generate a new code and retry.
- **Shared packs never change.** Editing a pack and sharing again creates a new code, so a friend's imported copy never changes under them.
- **Import:** one read of `shared_packs/{code}`. A missing doc gives the friendly "No pack with that code" error.
- **Size:** 50 questions is about 30 KB, far below Firestore's 1 MiB document limit.

### 2.8 `daily/{yyyy-MM-dd}`

The day's shared daily challenge (C-16 #123). The document id is the local date.

| Field | Type | Notes |
|---|---|---|
| `date` | string | Same as the doc id |
| `questions` | array\<QuestionCopy\> | 10 questions |
| `createdBy` | string | uid of the first player of the day |
| `createdAt` | timestamp | |

**Flow:**
1. Read `daily/{today}`.
2. If it's missing, fetch 10 questions from the API and create the doc in a transaction **only if it's still missing**.

If two phones race, the second transaction sees the first one's document and uses it, so both play the same set. The rules make the document **create-once, never update**.

*Assumption:* all players share one time zone (our class). Near midnight, players in different time zones could see different days. This is listed under Known bugs.

---

## 3. Security rules (D-17 #65)

| Path | Read | Create | Update | Delete |
|---|---|---|---|---|
| `profiles/{uid}` | signed-in | owner (non-guest), together with their `nicknames` doc, all counters 0 | owner only: one game added by the score transaction (`gamesPlayed + 1`, up to 50 answers and 55 points per answer), or the daily streak fields | never |
| `nicknames/{lower}` | signed-in | registered user, only if missing, and `uid == auth.uid` | never | never |
| `scores/{scoreId}` | owner | owner (non-guest), only if missing, with its profile update in the same transaction | never | never |
| `weekly/{w}/entries/{uid}` | signed-in | owner (non-guest), matching a score of the same player and week | owner, only if `bestPoints` increases | never |
| `challenges/{id}` | `fromUid` or `toUid` | `fromUid == auth.uid` (non-guest), to another player with a profile, `pending`, 5–50 questions | `toUid` only, once: `toResult`, `status`, `completedAt`, with the attempt in the same transaction | never |
| `challenges/{id}/attempts/{uid}` | challenge participants | `uid == auth.uid == toUid`, only if missing, completing the challenge in the same transaction | never | never |
| `shared_packs/{code}` | signed-in (guests too) | registered user, `authorUid == auth.uid` | never | never |
| `daily/{date}` | signed-in | signed-in, only if missing | never | never |

"Signed-in" includes anonymous guests. "Non-guest" means `request.auth.token.firebase.sign_in_provider != 'anonymous'`.

The rules are in `firebase/firestore.rules` and tested against the emulator in `firebase/rules-test` (see its README). Deploy changes with `firebase deploy --only firestore:rules`.

---

## 4. Indexes

| Query | Index | How it's created |
|---|---|---|
| `profiles` order by `totalPoints` desc | single-field | automatic |
| `weekly/{w}/entries` order by `bestPoints` desc | single-field | automatic |
| `challenges` where `toUid ==`, order by `createdAt` desc | composite `toUid ASC, createdAt DESC` | `firebase/firestore.indexes.json` (deployed) |
| `challenges` where `fromUid ==`, order by `createdAt` desc | composite `fromUid ASC, createdAt DESC` | `firebase/firestore.indexes.json` (deployed) |

All other reads are single documents by id (`nicknames`, `scores`, `attempts`, `shared_packs`, `daily`), which need no index.

---

## 5. Spark plan budget

The free plan allows 50,000 reads, 20,000 writes and 20,000 deletes per day, and 1 GiB of storage. **No Cloud Functions, no billing.**

- Leaderboard listeners are limited to **50** documents. A listener costs one read per document at start, then one read per change.
- Challenge listeners are limited to **30**.
- Uploading a score is 2 reads and up to 3 writes.
- History and charts come from SQLite, so they cost nothing.

A demo day with 4 phones uses well under 1% of the daily quota.

---

## 6. Known limitations (copy to the report's Known bugs)

1. **No server-side validation of scores.** Spark has no Cloud Functions, so the phone computes the score and the rules can only check its shape and limits, not that the game was really played. A modified app could upload a fake score.
2. **Notifications need the app to be running.** With no server push, "challenge received" and "result ready" come from Firestore listeners while the app process is alive (D-15). Ones missed while the app was closed are posted on the next start; see `NOTIFICATIONS.md`.
3. **Daily challenge and time zones.** The day boundary is the device's local midnight (section 2.8).
4. **Nickname changes aren't supported.** The nickname is copied into scores, weekly entries and challenges, so renaming would leave old copies behind.
