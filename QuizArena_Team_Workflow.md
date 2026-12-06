# Quiz Arena: 3-Week Team Workflow (4 members)

CSE 431 / CSE 442 Mobile Programming, Fall 2026, Major Task Option 2

> **Read this first: academic integrity.** The course gives 0 marks for AI-generated code, an AI-generated report, or an AI-generated app survey. This file is only a **planning aid**: it covers who does what, in what order, and how you know a task is done. It has no Dart code on purpose. Every line of code, every test, and every paragraph of the report must be written by the team member who owns it. Every member must also be able to explain their part on demo day, where technical questions are worth 2.5 of the 5 individual marks.

---

## 0. How to use this document

1. On **Day 1**, replace `Member A/B/C/D` with real names (section 2).
2. Turn every issue in section 8 into a **GitHub Issue**, and turn its sub-issues into task-list items or real sub-issues. Use the labels in section 4.4.
3. Each member works through **their own checklist** in section 7, top to bottom. A ⛔ item cannot start until the item it names is merged. A 🔓 item unblocks someone else, so finish those first and announce them in the team chat.
4. Hold a 10-minute stand-up every day (online is fine): what I merged, what I'm doing next, what is blocking me.

Legend: ⛔ = blocked by · 🔓 = unblocks · 🧪 = test task · 📄 = report task · 🏷️ = milestone tag

---

## 1. Spec summary (what must exist at the end)

| Req | Marks | What the grader checks |
|---|---|---|
| #1 UI | 2 | 7+ screens, M3 light/dark themes saved across launches, **no hard-coded colours or text styles** in widgets, phone + tablet/landscape layouts, rotation keeps state **and the timer**, voice available on main screens |
| #2 Mobile tech | 2 | One Dio client, dev/prod env via `--dart-define`, 4+ interceptors (dev-only logging, token header, error mapping, retry/backoff), API responses cached in SQLite, Firebase Auth + Firestore on **Spark only (no Cloud Functions)**, **own offline queue**, literature review + REST/HTTP analysis |
| #3 Database | 2 | 8 tables with relations and indexes, efficient queries, a justified conflict strategy, **encrypted DB**, Provider or Bloc |
| #4 Quality | 1 | TTS + speech recognition, 4 notification types that open the related screen, MVVM layers, validation rules |
| #5 Tests | 2 | Unit tests (models, repos, view-models, interceptors, core logic) with a **mocked API**, widget tests, integration tests, an adb auto-test script (bash or PowerShell) that writes logs, and a README |
| #6 Docs | 1 | Report sections, 15+ references, a hand-written survey, a git activity report, tags **MS1 / MS2 / Final**, and steady commits all along |
| Individual | 5 | Own contribution (1), demo of own features (1.5), technical Q&A (2.5) |

**Milestones** (dates are relative; put your real LMS dates here):

| Milestone | Plan day | Content | Graded? |
|---|---|---|---|
| **MS1** | End of Day 7 | Full layout of all screens, both themes, phone + tablet layouts. PDF: Dart code + screenshots + components used per layout | No, but tag `MS1` |
| **MS2** | End of Day 14 | Navigation to every page with content, Dio client + interceptors, Firebase sign-in, DB integration. PDF: code + screenshots + **list of test case scenarios** | No, but tag `MS2` |
| **Final** | Day 20 (Day 21 is buffer) | Everything (#1–#6), APK, test package, report, video, demo | Yes, tag `Final` |

> ⚠️ A late final delivery costs 50% (up to 3 days late) or 100% (more than 3 days). Day 21 exists **only** as a buffer.

---

## 2. Team roles (balanced, each one defensible on demo day)

Each member owns a **vertical slice**: their screens, view-models, repositories, data sources, tests, and report sections. That way everyone can demo working features *and* answer deep questions about their layer.

| | Member A: **Core & Network** | Member B: **Game Engine & Voice** | Member C: **Local Data & Offline** | Member D: **Firebase & Social** |
|---|---|---|---|---|
| Name | _________ | _________ | _________ | _________ |
| Screens | Home (#2), Settings section of Profile (theme toggle) | Game Setup (#3), Question (#4), Results & Review (#5) | Question Packs (#7): list, editor, import | Splash & Auth (#1), Leaderboards & Profile (#6) |
| Logic | Env config, Dio client, 4+ interceptors, OpenTDB API, decoding, TriviaRepository, connectivity, theme system, router, DI | Game state machine, scoring + time bonus + streaks, 50/50 + skip, timer that survives rotation, pass-and-play, TTS, speech recognition, voice on main screens | SQLite schema (8 tables), SQLCipher encryption, DAOs, question cache with no-repeat, match history, pending queue + sync service, local packs + custom question validation | Auth (email, recovery, guest), profiles + unique nickname, global/weekly leaderboards, challenges (exact question set, first attempt only, compare), shared packs, Firestore rules, notifications + deep links, accuracy charts |
| Spec reqs | #1 (theme), #2 (Dio) | #1 (responsive), #4 (voice), #5 core logic | #2 (offline queue), #3 | #2 (Firebase), #4 (notifications) |
| Tests | Interceptors, decoding, token recovery, TriviaRepository, theme persistence | Scoring, streaks, 50/50, state machine, GameViewModel, Question widget tests, the **solo game integration test** | DAOs, no-repeat, queue idempotency, MatchRepository, pack validation, Packs widget test | Auth VM, nickname validation, challenge compare, weekly-best logic, leaderboard repo (fake Firestore), notification routing |
| Extra | **Auto-test script + README**, CI, git report, tags, final APK | 2-minute video (lead) | Known-bugs section (compiler) | Survey comparison table + work statement (compiler) |

**Why this is balanced:** each member has 1–3 screens, one hard technical core (interceptors / game state + timer / sync + encryption / Firestore transactions + notifications), about 8–12 unit tests, and 4 literature references.

---

## 3. Shared contracts (Day 1–2): the anti-merge-conflict foundation

Nobody starts feature work until **Contracts v1** is merged (end of Day 2). After that, a contract changes only through a PR labelled `contract-change` that **all 4 members approve**.

### 3.1 Tech decisions (decide together on Day 1, write them in `docs/DECISIONS.md`)

| Topic | Recommended choice | Why |
|---|---|---|
| State management | **Provider + ChangeNotifier** | Simple to explain in Q&A, and the spec allows it |
| Navigation | `go_router` with named routes | Deep links from notifications map directly to routes |
| SQLite | `sqflite_sqlcipher` + key in `flutter_secure_storage` | Encrypted at rest |
| DB in tests | `sqflite_common_ffi` (in-memory) | DAO tests run on desktop without a device |
| Mocks | `mocktail` (no code generation) | No generated files, so no conflicts in generated code |
| HTTP mocking | `http_mock_adapter` or a mocktail `Dio` / `HttpClientAdapter` | The API is mocked, so tests run offline |
| Firebase fakes | `fake_cloud_firestore`, `firebase_auth_mocks` | Repo tests without the network |
| Voice | `flutter_tts`, `speech_to_text` | Free, work on the emulator (mic needs host audio enabled) |
| Notifications | `flutter_local_notifications` + `timezone` | No Cloud Functions/FCM server on Spark, so notifications are **local**, triggered by Firestore listeners and schedules |
| Charts | `fl_chart` | Accuracy charts |
| Misc | `connectivity_plus`, `uuid`, `intl`, `shared_preferences`, `path` | |
| Commit style | Conventional Commits (`feat(game): …`, `fix(data): …`, `test(core): …`) | Clean git report |

> **Ask once, add once:** Member A adds **every** dependency above to `pubspec.yaml` on Day 1. Later dependency requests go through an issue to A. Nobody else edits `pubspec.yaml`. This removes the #1 source of merge conflicts.

### 3.2 Folder structure and ownership

The owner is the only person who edits a path without asking. Others open a PR and request the owner's review.

```
quiz_arena/
├── android/                          A   (permissions for ALL features added on Day 1: INTERNET,
│                                          RECORD_AUDIO, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM…)
│   └── app/google-services.json      D
├── lib/
│   ├── main.dart                     A   (reads env, inits Firebase, DB, DI; no feature code)
│   ├── app/
│   │   ├── app.dart                  A   (MaterialApp.router, theme mode)
│   │   ├── router/
│   │   │   ├── route_names.dart      A   (ALL route names + param keys, frozen Day 2)
│   │   │   ├── app_router.dart       A   (assembles the route lists below)
│   │   │   ├── core_routes.dart      A
│   │   │   ├── game_routes.dart      B
│   │   │   ├── data_routes.dart      C
│   │   │   └── social_routes.dart    D
│   │   └── di/
│   │       ├── providers.dart        A   (combines the 4 lists below, plus a "useFakes" switch)
│   │       ├── core_providers.dart   A
│   │       ├── game_providers.dart   B
│   │       ├── data_providers.dart   C
│   │       └── social_providers.dart D
│   ├── core/
│   │   ├── config/env_config.dart    A
│   │   ├── theme/                    A   (color schemes, text theme, spacing/radius ThemeExtension)
│   │   ├── errors/app_exception.dart A   (exception hierarchy shared by all)
│   │   ├── responsive/               A   (breakpoints, ResponsiveLayout widget)
│   │   ├── widgets/                  A   (shared buttons, empty/error/loading states)
│   │   ├── connectivity/             A
│   │   └── validation/
│   │       ├── game_validators.dart    B (5–50 questions, unique pass-and-play names)
│   │       ├── pack_validators.dart    C (custom question rules)
│   │       └── profile_validators.dart D (nickname 3–15, email, password)
│   ├── domain/
│   │   ├── models/                   (see 3.4: each file has ONE owner)
│   │   ├── repositories/             (abstract interfaces: see 3.3; frozen Day 2)
│   │   └── game/                     B   (state machine, scoring, lifelines; pure Dart, no Flutter)
│   │       └── challenge_compare.dart D
│   ├── data/
│   │   ├── remote/trivia/            A   (dio_client, interceptors/, trivia_api, DTOs)
│   │   ├── remote/firebase/          D   (auth, profiles, leaderboards, challenges, shared packs)
│   │   ├── local/                    C   (app_database, migrations, daos/, db_key_store)
│   │   ├── sync/                     C   (pending queue, sync_service)
│   │   └── repositories/             owner of each interface implements it (*_impl.dart)
│   ├── services/
│   │   ├── voice/                    B   (tts_service, speech_service, answer_parser)
│   │   └── notifications/            D   (notification_service, payload → route mapper)
│   └── features/                     one folder per screen: view(s) + view_model + widgets/
│       ├── splash_auth/              D
│       ├── home/                     A
│       ├── game_setup/               B
│       ├── question/                 B
│       ├── results/                  B
│       ├── leaderboard_profile/      D   (Settings tab content: A, in features/settings/)
│       ├── settings/                 A
│       └── question_packs/           C
├── test/
│   ├── fixtures/                     A owns the folder; each member adds their own JSON files
│   ├── core/  A   ├── game/  B   ├── data/  C   └── social/  D
├── integration_test/                 B (solo flow), C (offline flow), D (auth + challenge flow)
├── test_driver/ + scripts/           A   (auto_test.sh / auto_test.ps1, README_TESTS.md)
└── docs/                             report chapters, one file per owner (see section 9)
```

**Rule:** a file under `features/x/` may import from `domain/`, `core/`, and `services/`. It never imports from `data/`. View-models get repositories **only** through the DI providers. This is MVVM, and it is also what keeps people out of each other's files.

### 3.3 Abstract repositories and services (frozen at end of Day 2)

Write these as abstract classes in `lib/domain/repositories/`. Each one gets a **fake implementation** (in-memory, with hard-coded sample data) in the same PR, so every screen can be built before the real backend exists.

| Interface | Owner (impl) | Methods (name: input → output) | Used by |
|---|---|---|---|
| `TriviaRepository` | A | `getCategories(forceRefresh)` → list of Category (API first, falls back to cache) · `getQuestions(categoryId?, difficulty?, amount)` → list of Question (online: fetch + cache; offline: unused cached questions) · `resetSession()` | B (setup, game), C (cache) |
| `QuestionCacheDao` | C | `upsertQuestions(list)` · `takeUnused(categoryId, difficulty?, n)` → list (marks them used, resets the category when exhausted) · `countAvailable(categoryId)` · `upsertCategories` / `getCategories` | A (TriviaRepository impl) |
| `MatchRepository` | C | `saveMatch(match, answers)` (one transaction, also enqueues a pending score) · `getHistory(playerId, limit)` · `getMatchDetail(matchId)` · `getAccuracyStats(playerId)` → per-category accuracy | B (results), D (profile charts) |
| `PendingScoreQueue` | C | `enqueue(PendingScore)` · `pending()` · `markUploaded(scoreId)` · `flush()` → number uploaded · `watchPendingCount()` stream | B (after a match), A (home sync badge) |
| `PackRepository` | C | `list()` · `get(id)` · `create(pack)` · `update(pack)` · `delete(id)` · `share(id)` → share code (calls D's remote) · `importByCode(code)` | B (custom pack game), C UI |
| `SharedPackRemote` | D | `upload(pack)` → share code · `download(code)` → pack | C (`PackRepository.share/import`) |
| `AuthRepository` | D | `authStateChanges()` stream · `signIn(email, pw)` · `register(email, pw, nickname)` · `sendPasswordReset(email)` · `signInAsGuest()` · `signOut()` · `currentUser` | everyone (guest checks) |
| `ProfileRepository` | D | `isNicknameAvailable(n)` · `getProfile(uid)` · `updateStreak(...)` · `watchProfile(uid)` | A (home streak), D UI |
| `LeaderboardRepository` | D | `watchGlobal(limit)` · `watchWeekly(weekId, limit)` · `submitScore(PendingScore)` (**idempotent**, see 5.4) | C (sync flush), D UI |
| `ChallengeRepository` | D | `create(toUid, questions, myResult)` → challengeId · `watchIncoming()` · `watchSent()` · `submitAttempt(challengeId, result)` (**first attempt only**) · `getChallenge(id)` (returns the exact question set) | B (plays a challenge), D UI |
| `SettingsRepository` | A | `themeMode` get/set · `voiceEnabled` get/set · `dailyReminderTime` get/set | A UI, B (voice), D (notifications) |
| `VoiceService` | B | `speakQuestion(question)` · `stop()` · `listenForAnswer(options)` → chosen index or null · `isAvailable` | B screens, voice commands on Home/Setup |
| `NotificationService` | D | `init(onTapRoute)` · `showChallengeReceived(...)` · `showResultReady(...)` · `scheduleDailyReminder(time)` · `scheduleStreakWarning(...)` · `cancelAll()` | B (after challenge), A (settings) |

### 3.4 Shared models (frozen at end of Day 2)

Put these in `lib/domain/models/`. The **field list** is the contract. The owner writes the class, `fromJson`/`toJson`/`fromMap`/`toMap`, and the tests.

| Model | Owner | Key fields |
|---|---|---|
| `Category` | A | id, name, questionCount? |
| `Question` | A | id (stable hash of text + category), categoryId, difficulty, text, options (4, shuffled once), correctIndex, source (api / pack) |
| `Player` | C | id, nickname, isGuest, createdAt |
| `Match` | C | id (uuid), mode (solo / passAndPlay / challenge / pack), categoryId?, difficulty?, startedAt, finishedAt, players + scores |
| `MatchAnswer` | C | matchId, questionId, playerId, chosenIndex?, isCorrect, timeTakenMs, usedFiftyFifty, skipped |
| `PendingScore` | C | scoreId (uuid, **made once at match end**), uid, points, correct, total, weekId, createdAt, attempts, status |
| `QuestionPack` / `PackQuestion` | C | id, title, description, authorUid, shareCode?, questions (text, 4 options, correctIndex) |
| `GameConfig` | B | mode, categoryId?, difficulty?, amount (5–50), playerNames (1–4), timePerQuestionSec, packId?, challengeId? |
| `GameSession` / `GameState` | B | state (setup / playing / finished), questions, currentIndex, perPlayer score + streak, deadline (timestamp), lifelines left |
| `ScoreBreakdown` | B | base, timeBonus, streakBonus, total |
| `UserProfile` | D | uid, nickname, nicknameLower, totalPoints, gamesPlayed, currentStreak, lastPlayedDate |
| `LeaderboardEntry` | D | uid, nickname, points, rank? |
| `Challenge` / `ChallengeAttempt` | D | id, fromUid, toUid, questions (full copies), fromResult, toResult?, status (pending / completed), createdAt |

### 3.5 Theme tokens (A, Day 2)

* `ColorScheme.fromSeed` for light and dark, with one seed colour agreed by the team.
* A `ThemeExtension` called `AppSpacing` (xs 4, sm 8, md 16, lg 24, xl 32) and `AppRadii`. Add `QuizColors` for correct, wrong, and timer-warning colours, with **both** light and dark values.
* A text theme built from the M3 type scale. Widgets use `Theme.of(context).textTheme.*` only.
* Code review rule: a PR that contains `Color(0x`, `Colors.`, or a literal `TextStyle(` inside `features/` is rejected. Add a CI grep check for it (A).

### 3.6 Responsive contract (A, Day 2)

* Breakpoint: **width ≥ 600 dp or landscape** counts as the "wide" layout.
* `ResponsiveLayout(phone: …, wide: …)` is a shared widget. Each screen owner builds both variants.
* Question screen: answers in **1 column on phone** and a **2×2 grid on wide**.
* **Rotation rule (everyone):** state lives in view-models provided **above** the screen's widget tree, never in a `StatefulWidget` that rotation rebuilds. Text fields use controllers held by the view-model or restored state.

### 3.7 Routes (A, Day 2, frozen)

| Route | Name | Params | Owner |
|---|---|---|---|
| `/` | splash | | D |
| `/auth` | auth (tabs: login / register / recover) | | D |
| `/home` | home | | A |
| `/setup` | gameSetup | `mode`, optional `packId` | B |
| `/play` | question | config passed in `extra` | B |
| `/challenge/:id/play` | challengePlay | `id` | B (loads via D's repo) |
| `/results/:matchId` | results | `matchId` | B |
| `/leaderboard` | leaderboard (tabs: global / weekly) | | D |
| `/profile` | profile (tabs: stats / history / challenges / settings) | optional `tab` | D (settings tab: A) |
| `/challenges/:id` | challengeDetail | `id` | D |
| `/packs` | packs | | C |
| `/packs/edit/:id?` | packEditor | optional `id` | C |
| `/packs/import` | packImport | optional `code` | C |

Notification deep links (D) map to: challenge received → `/challenges/:id`, result ready → `/challenges/:id`, daily reminder → `/home`, streak ending → `/home`.

### 3.8 Exceptions (A, Day 2)

`AppException` (message, cause) with subclasses `NetworkException`, `TimeoutException`, `RateLimitException`, `NoResultsException` (OpenTDB code 1), `InvalidParameterException` (code 2), `TokenException` (codes 3 and 4, usually handled silently), `ServerException`, `AuthException`, `ValidationException`, `ConflictException` (for example, a challenge that was already attempted), and `StorageException`. View-models show `exception.message`. They never show raw Dio or Firebase errors.

---

## 4. Git workflow and PR rules

### 4.1 Branches

* `main`: protected, release-only. It moves only at MS1, MS2, and Final (merged from `develop`).
* `develop`: integration branch, protected, needs 1 approving review and green CI.
* Feature branches: `<member-initial>/<issue#>-<short-name>`, for example `b/23-scoring-engine`.
* Short-lived: **at most 2 days** per branch. Merge small PRs often instead of one big PR.

### 4.2 PR rules

1. PR title follows Conventional Commits and links its issue (`Closes #23`).
2. The PR touches **only paths you own** (section 3.2). If it must touch someone else's file, request that owner as reviewer.
3. CI must pass: `flutter analyze` (no warnings), `dart format --set-exit-if-changed .`, `flutter test`, and the hard-coded-style grep.
4. Each PR includes the **tests** for the logic it adds. Screenshots are required for UI PRs (phone + tablet, light + dark).
5. Reviewer rotation: A→B, B→C, C→D, D→A. Review within **12 hours**. Reviewing also means you can answer questions on demo day about the code you reviewed.
6. Use **"Create a merge commit"** or **rebase-merge**, *not squash*. Squash collapses your daily commits, and the grader looks at commit days and times per person.
7. Rebase your branch on `develop` every morning (`git pull --rebase origin develop`).

### 4.3 Commit hygiene (the course gives 0 for few or last-minute commits)

* Every member commits **on at least 5 days per week**, in small, meaningful commits.
* Never commit for someone else and never pair on one account, because the work statement must match `git log --author`.
* Do **not** commit secrets other than `google-services.json` (fine in a private repo). Never commit the DB encryption key.

### 4.4 Labels and board

Labels: `area:core` (A), `area:game` (B), `area:data` (C), `area:social` (D), `ms1`, `ms2`, `final`, `contract-change`, `blocker`, `test`, `docs`, `bug`.
GitHub Project board columns: Backlog → Ready (all ⛔ cleared) → In progress → In review → Done.

### 4.5 Tags (A)

* `git tag -a MS1 -m "Milestone 1: layouts"` on `main` at the end of Day 7, then push tags.
* `MS2` at the end of Day 14, and `Final` on Day 20.
* Screenshot the tags page and commit graph for the git report.

---

## 5. Key technical rules the team must agree on (and be able to explain)

These are design decisions to discuss, not code. Write the final versions in `docs/DECISIONS.md`.

### 5.1 Open Trivia DB facts (check them yourselves against the API docs)

* Endpoints: categories `api_category.php`; questions `api.php?amount=&category=&difficulty=&type=multiple&encode=url3986&token=`; token `api_token.php?command=request`, and `command=reset&token=`; optional count `api_count.php?category=`.
* `response_code` in the **JSON body** (often with HTTP 200): 0 success, 1 no results, 2 invalid parameter, 3 token not found, 4 token empty (all questions used), 5 rate limit. Rate limits can also arrive as HTTP 429.
* Rate limit: about **one request per 5 seconds per IP**. `amount` is at most 50, which matches the 5–50 validation rule.
* Session tokens expire after a few hours of inactivity, so the app must be able to recover.

### 5.2 Interceptor chain (A)

Order matters, so justify it in the report:

1. **Logging interceptor:** added only when `ENV=dev`, and it logs method, URL, status, and duration.
2. **Token (header) interceptor:** on question requests, adds `token` (gets one first if none is stored). In `onResponse`, if `response_code` is 3 or 4, it requests (or resets) the token and **retries the same request once**.
3. **Retry/rate-limit interceptor:** on timeouts, 5xx, 429, or code 5, it waits with exponential backoff (starting at 5 s for rate limits, at most 3 tries). A request-spacing gate also makes sure requests are at least 5 s apart.
4. **Error-mapping interceptor:** converts Dio errors and codes 1, 2, and 5 into `AppException` subclasses with friendly messages.

`EnvConfig` reads `--dart-define=ENV=dev|prod`. That decides base URL, connect/receive timeouts, default headers, and whether logging is on. Nothing in a view or view-model mentions a URL.

### 5.3 Encoding

Request `encode=url3986` (or `base64`). Decoding happens in `Question.fromJson` (A), and the unit tests use real encoded fixture JSON.

### 5.4 Conflict strategy (C + D, justify in report)

| Conflict | Strategy |
|---|---|
| Score upload retried after a lost connection | `scoreId` is created **once** at match end and stored in `pending_scores`. Firestore writes go to `scores/{scoreId}` inside a **transaction**: if the doc already exists, do nothing. Totals are only incremented in the same transaction that creates the doc. This makes the upload idempotent. |
| Same challenge attempted twice | `challenges/{id}/attempts/{uid}` is created in a transaction that fails if it already exists. Locally, the challenge row is marked attempted before play starts. Only the first **completed** attempt counts, and a new attempt is blocked in the UI and by the repository. |
| Best weekly score | `weekly/{weekId}/entries/{uid}` is updated in a transaction **only if the new points are higher**. `weekId` is the ISO week (for example `2026-W48`) computed in one shared util. |
| Offline no-repeat | `cached_questions.used` flag (plus `last_used_at`). `takeUnused` selects unused questions of that category; when none are left, it resets that category's flags and then selects. |
| Global leaderboard | `profiles/{uid}.totalPoints` is incremented only in the idempotent score transaction above. |

Firestore **security rules** (D) enforce: users write only their own profile, nickname docs are unique (`nicknames/{lower}` doc reserved in a transaction at registration), and an attempt can't be overwritten.

### 5.5 Rotation-safe timer (B)

Store the **deadline timestamp** in `GameSession`, not a countdown that ticks inside a widget. The UI ticker only displays `deadline − now`. Because the view-model lives above the route, rotation rebuilds the layout and never resets the timer. Pausing for app background is a team decision, so write it down.

### 5.6 Encryption (C)

SQLCipher DB, with a random 32-byte key created on first launch and kept in `flutter_secure_storage`. Optionally also close the DB on `AppLifecycleState.paused` and reopen it on resume, to match "encrypted when the app is inactive" exactly. Explain this in the report.

### 5.7 Guest mode (D + B)

Guests use Firebase **anonymous auth**. They can play solo, pass-and-play, and pack games, and their history is saved locally. Leaderboard upload and challenges need a registered account, and the UI shows "Sign up to compete". Optional: link the anonymous account to email at registration so history is kept.

### 5.8 Notifications on Spark (D)

There are no Cloud Functions, so there is no server push.
* **Challenge received / result ready:** Firestore snapshot listeners while the app runs (foreground + background while the process is alive) trigger local notifications.
* **Daily reminder:** scheduled local notification.
* **Streak ending:** scheduled for the evening if `lastPlayedDate` is not today, and rescheduled after each match.
List this limitation in "Known bugs / limitations".

---

## 6. Timeline: 3 weeks, day by day

### Week 1: Contracts and full layouts → MS1

| Day | Member A (Core & Network) | Member B (Game & Voice) | Member C (Local Data & Offline) | Member D (Firebase & Social) |
|---|---|---|---|---|
| **1** | **ALL (2 h kickoff):** read spec together, fill section 2, agree section 3.1, create GitHub issues from section 8. Then: A-01 repo + project + pubspec + CI + branch protection 🔓 | B-01 write `GameConfig`, `GameSession`, `ScoreBreakdown` field lists + game rules doc (scoring, streak, lifelines) | C-01 DB schema design (ERD, columns, FKs, indexes) + local model field lists | D-01 create Firebase project (Spark), enable Email + Anonymous auth, Firestore data model doc |
| **2** | A-02 theme tokens, A-03 router + route names, DI skeleton with `useFakes`, exceptions 🔓 | B-02 fake trivia data fixtures + `FakeTriviaRepository` 🔓 | C-02 abstract DAO/repo interfaces + fakes (`FakeMatchRepository`, `FakePackRepository`, `FakePendingScoreQueue`) 🔓 | D-02 `flutterfire configure`, auth/profile/leaderboard/challenge interfaces + fakes 🔓 |
| | **End of Day 2: Contracts v1 merged into `develop` by everyone. Contract freeze.** | | | |
| **3** | A-04 `ResponsiveLayout` + shared widgets (loading/error/empty) 🔓 | B-03 Game Setup layout (phone + wide) | C-03 Packs list layout | D-03 Splash with animated logo |
| **4** | A-05 Home layout (daily challenge card, streak, 4 mode tiles) | B-04 Question screen layout (1-col / 2×2, timer, score, lifelines) | C-04 Pack editor layout (4 options, correct-answer selector) + import screen | D-04 Auth layouts (login / register / recover / guest button) |
| **5** | A-06 Settings tab layout + theme switch saved (shared_preferences) | B-04 continued: both themes, landscape polish | C-05 Start DB: `app_database` open/create all 8 tables (no encryption yet) | D-05 Leaderboards layout (global/weekly tabs) |
| **6** | A-07 Start `EnvConfig` + Dio client (no interceptors yet) | B-05 Results & Review layout (per-answer list, time taken) | C-05 continued: migrations v1, indexes | D-06 Profile layout (stats, history list, challenges list, chart placeholder) |
| **7** | **MS1 day (ALL):** visual check of every screen in light + dark and phone + tablet → each member screenshots own screens and pastes own Dart files into the shared Word doc → A merges `develop`→`main`, tags `MS1` 🏷️, exports PDF | | | |

### Week 2: Real data layer and navigation → MS2

| Day | Member A | Member B | Member C | Member D |
|---|---|---|---|---|
| **8** | A-08 logging + token interceptor | B-06 game state machine (setup → playing → finished) + unit tests 🧪 | C-06 DAOs: players, categories, cached_questions 🔓 (for A-11) | D-07 real `AuthRepository` (email, reset, anonymous) + Auth VM |
| **9** | A-09 retry/rate-limit + error-mapping interceptors 🧪 | B-07 scoring (time bonus + streak) + 50/50 + skip, with unit tests 🧪 | C-07 DAOs: matches, match_answers, question_packs, pack_questions | D-08 profiles + unique nickname (reservation transaction) + validators 🧪 |
| **10** | A-10 `TriviaApi` + `Question`/`Category` decoding + fixture tests 🧪 | B-08 `GameViewModel` wired to fakes: timer (deadline-based), answer, lifelines, next | C-08 `MatchRepository` (save in one transaction, history, stats) 🔓 (for B-10, D-12) | D-09 splash routing: logged in → home, otherwise auth; guest flag 🔓 |
| **11** | A-11 `TriviaRepository` impl: API + cache via C's DAO, offline fallback ⛔ C-06 | B-09 Game Setup VM: categories from `TriviaRepository`, validation (5–50, names) ⛔ A-10 (use fake until merged) | C-09 offline no-repeat logic in `takeUnused` + tests 🧪 | D-10 `LeaderboardRepository`: watch global/weekly + idempotent `submitScore` 🔓 (for C-11) |
| **12** | A-12 connectivity service + sync badge on Home | B-10 Results: save match via `MatchRepository` + enqueue score ⛔ C-08 | C-10 SQLCipher encryption + key store + lifecycle close/open | D-11 weekly-best transaction + `weekId` util + tests 🧪 |
| **13** | A-13 swap DI from fakes to real (per area, with each owner) + interceptor tests finished 🧪 | B-11 pass-and-play (2–4 players, turn hand-off screen, per-player scores) | C-11 `PendingScoreQueue` + `SyncService` flush on reconnect ⛔ D-10, A-12 | D-12 `ChallengeRepository`: create (exact questions), watch, first-attempt transaction |
| **14** | **MS2 day (ALL):** full navigation click-through on a clean emulator with real API, real sign-in, and real DB → each member writes **their test case scenarios** in the MS2 doc → A tags `MS2` 🏷️ and exports PDF | | | |

### Week 3: Advanced features, tests, docs → Final

| Day | Member A | Member B | Member C | Member D |
|---|---|---|---|---|
| **15** | A-14 auto-test script v1 (install APK, run unit + widget tests, write logs) | B-12 TTS: read question + 4 options; settings toggle | C-12 Packs: real CRUD + `pack_validators` + tests 🧪 | D-13 Challenge UI: send from Results, inbox, detail with compare 🔓 (for B-14) |
| **16** | A-15 Home wired: daily challenge, streak from profile, real mode routing | B-13 speech recognition + answer parser ("A", "option B", answer text) + tests 🧪 | C-13 Pack share/import via D's `SharedPackRemote` ⛔ D-14 | D-14 `SharedPackRemote` (upload → code, download) 🔓 (for C-13) |
| **17** | A-16 auto-test script v2: integration tests on emulator + PowerShell/bash variant + README | B-14 play challenge (exact question set) + submit attempt + rotation tests ⛔ D-13 | C-14 Profile stats queries (accuracy per category, history paging) 🔓 (for D-16) | D-15 notifications: 4 types + tap → route |
| **18** | A-17 error UX everywhere (offline banner, friendly messages) + theme lint sweep | B-15 voice commands on main screens (Home, Setup, Question) + widget tests 🧪 | C-15 offline integration test (airplane mode → play → reconnect → uploaded once) 🧪 | D-16 accuracy charts (fl_chart) + match history in Profile ⛔ C-14 |
| **19** | **Feature freeze. Bug bash (ALL)** with 2 emulators: challenge A→B, offline queue, rotation mid-question, dark mode on every screen. Log bugs as issues. Fix only `bug` issues from now on. | | | |
| **20** | A: final auto-test run log, git report, tag `Final` 🏷️, build release APK `grp_num_std_name.apk` | B: record + edit 2-min video, upload unlisted | C: compile Known bugs, DB/conflict chapter final | D: compile survey table + work statement |
| | **ALL:** finish own report chapters, proofread, export PDF, **each member uploads all items to LMS individually** | | | |
| **21** | **Buffer + demo rehearsal:** each member presents their part in 3 minutes, then the others ask 5 hard questions (section 10) | | | |

### Dependency graph (critical path)

```mermaid
graph LR
  A01[A-01 Project + pubspec + CI] --> ALL2[Day 2 Contracts v1]
  A02[A-02 Theme] --> ALL2
  A03[A-03 Router + DI] --> ALL2
  C02[C-02 DAO interfaces + fakes] --> ALL2
  D02[D-02 Social interfaces + fakes] --> ALL2
  B02[B-02 Fake trivia repo] --> ALL2
  ALL2 --> MS1[MS1 layouts]
  C06[C-06 Question cache DAO] --> A11[A-11 TriviaRepository impl]
  A10[A-10 TriviaApi + decoding] --> A11
  A10 --> B09[B-09 Setup VM real categories]
  C08[C-08 MatchRepository] --> B10[B-10 Results save + enqueue]
  C08 --> C14[C-14 Stats queries]
  D10[D-10 Leaderboard submitScore] --> C11[C-11 Queue + SyncService]
  A12[A-12 Connectivity] --> C11
  D12[D-12 ChallengeRepository] --> D13[D-13 Challenge UI]
  D13 --> B14[B-14 Play challenge]
  D14[D-14 SharedPackRemote] --> C13[C-13 Pack share/import]
  C14 --> D16[D-16 Charts + history]
  B10 --> IT[B-16 Solo integration test]
  C11 --> IT
```

**Unblock-first rule:** a 🔓 task always goes before your non-blocking tasks, even if it's less fun.

---

## 7. Per-member ordered checklists

Work top to bottom. Tick an item only when its PR is **merged** into `develop`.

### Member A: Core & Network

- [ ] **A-01** Repo, Flutter project, all dependencies, folders, lints, CI, branch protection 🔓 *(blocks everyone, Day 1)*
- [ ] **A-02** Theme tokens (light/dark, spacing, quiz colours) 🔓 *(blocks all UI)*
- [ ] **A-03** Route names, router assembly, DI skeleton with `useFakes`, `AppException` 🔓 *(blocks all UI)*
- [ ] **A-04** `ResponsiveLayout` + shared state widgets 🔓 *(blocks B-03…, C-03…, D-03…)*
- [ ] **A-05** Home layout
- [ ] **A-06** Settings tab + saved theme mode 🧪
- [ ] **A-07** `EnvConfig` + base Dio client
- [ ] **A-08** Logging + token interceptor 🧪
- [ ] **A-09** Retry/rate-limit + error-mapping interceptors 🧪
- [ ] **A-10** `TriviaApi` + `Question`/`Category` decoding 🧪 🔓 *(B-09)*
- [ ] **A-11** `TriviaRepository` impl with cache ⛔ C-06 🧪
- [ ] **A-12** Connectivity service + sync badge 🔓 *(C-11)*
- [ ] **A-13** Switch DI to real implementations (with each owner)
- [ ] 🏷️ Tag MS1 (Day 7), MS2 (Day 14)
- [ ] **A-14** Auto-test script v1
- [ ] **A-15** Home wired to real data ⛔ D-08 (streak), C-11 (pending count)
- [ ] **A-16** Auto-test script v2 + README ⛔ B-16, C-15 (integration tests exist)
- [ ] **A-17** Error UX + theme lint sweep
- [ ] 📄 **A-DOC** Introduction, REST/HTTP analysis, lit review refs 1–4, code architecture overview, test scoreboard, git report
- [ ] 🏷️ Final tag + release APK

### Member B: Game Engine & Voice

- [ ] **B-01** Game models + written game rules 🔓 *(contract)*
- [ ] **B-02** Trivia fixtures + `FakeTriviaRepository` 🔓 *(lets everyone show real-looking questions)*
- [ ] **B-03** Game Setup layout ⛔ A-02, A-04
- [ ] **B-04** Question layout (1-col / 2×2, timer, lifelines)
- [ ] **B-05** Results & Review layout
- [ ] **B-06** Game state machine 🧪
- [ ] **B-07** Scoring + streak + 50/50 + skip 🧪
- [ ] **B-08** `GameViewModel` (deadline timer, rotation-safe) 🧪
- [ ] **B-09** Game Setup VM with real categories + validation ⛔ A-10 🧪
- [ ] **B-10** Save match + enqueue score ⛔ C-08
- [ ] **B-11** Pass-and-play 🧪
- [ ] **B-12** TTS
- [ ] **B-13** Speech recognition + answer parser 🧪
- [ ] **B-14** Play a challenge (exact set) ⛔ D-13
- [ ] **B-15** Voice commands on main screens + widget tests 🧪
- [ ] **B-16** Solo-game integration test ⛔ B-10, C-11 🧪 🔓 *(A-16)*
- [ ] 📄 **B-DOC** UI design chapter (compiler) + own screenshots, lit review refs 5–8, game logic code description, own test cases
- [ ] 🎬 2-minute video

### Member C: Local Data & Offline

- [ ] **C-01** ERD + schema doc 🔓 *(contract)*
- [ ] **C-02** DAO/repo interfaces + fakes 🔓 *(contract)*
- [ ] **C-03** Packs list layout ⛔ A-02, A-04
- [ ] **C-04** Pack editor + import layouts
- [ ] **C-05** `app_database`: 8 tables, FKs, indexes, migrations
- [ ] **C-06** DAOs: players, categories, cached_questions 🧪 🔓 *(A-11)*
- [ ] **C-07** DAOs: matches, match_answers, packs, pack_questions 🧪
- [ ] **C-08** `MatchRepository` 🧪 🔓 *(B-10, C-14)*
- [ ] **C-09** Offline no-repeat 🧪
- [ ] **C-10** SQLCipher encryption + key store + lifecycle
- [ ] **C-11** `PendingScoreQueue` + `SyncService` ⛔ D-10, A-12 🧪
- [ ] **C-12** Pack CRUD + validators 🧪
- [ ] **C-13** Pack share/import ⛔ D-14
- [ ] **C-14** Stats queries 🔓 *(D-16)*
- [ ] **C-15** Offline integration test 🧪 🔓 *(A-16)*
- [ ] 📄 **C-DOC** Database design + conflict strategy chapter, lit review refs 9–12, own test cases, Known bugs (compiler)

### Member D: Firebase & Social

- [ ] **D-01** Firebase project + Firestore data model doc 🔓 *(contract)*
- [ ] **D-02** `flutterfire configure` + social interfaces + fakes 🔓 *(contract)*
- [ ] **D-03** Splash layout ⛔ A-02, A-04
- [ ] **D-04** Auth layouts
- [ ] **D-05** Leaderboards layout
- [ ] **D-06** Profile layout
- [ ] **D-07** Real `AuthRepository` + Auth VM 🧪
- [ ] **D-08** Profiles + unique nickname 🧪 🔓 *(A-15 streak)*
- [ ] **D-09** Splash routing + guest flag
- [ ] **D-10** `LeaderboardRepository` + idempotent `submitScore` 🧪 🔓 *(C-11)*
- [ ] **D-11** Weekly best + `weekId` util 🧪
- [ ] **D-12** `ChallengeRepository` (first attempt only) 🧪
- [ ] **D-13** Challenge UI + compare 🧪 🔓 *(B-14)*
- [ ] **D-14** `SharedPackRemote` 🔓 *(C-13)*
- [ ] **D-15** Notifications (4 types + deep links) 🧪
- [ ] **D-16** Accuracy charts + history ⛔ C-14
- [ ] **D-17** Firestore security rules + 2-emulator challenge test
- [ ] 📄 **D-DOC** Survey comparison table (compiler) + own 2 apps, lit review refs 13–16, Firebase/social code description, own test cases, Work statement (compiler)

---

## 8. Issues with sub-issues and acceptance criteria

Copy each block into GitHub. **AC** = acceptance criteria, meaning the reviewer checks each one before approving.

### 8.1 Member A: Core & Network

#### A-01 Project bootstrap 🔓 `ms1` `area:core`
- [ ] A-01.1 Create private repo, add instructor + all members, add `.gitignore` for Flutter
- [ ] A-01.2 `flutter create` with org id, set min SDK, app name "Quiz Arena"
- [ ] A-01.3 Add **all** dependencies from section 3.1 to `pubspec.yaml`
- [ ] A-01.4 Create the full folder tree from 3.2, with an empty `.gitkeep` or a `README.md` in each folder
- [ ] A-01.5 Add **all** Android permissions for every feature
- [ ] A-01.6 `analysis_options.yaml` (flutter_lints + a few stricter rules)
- [ ] A-01.7 GitHub Actions: analyze, format check, test, hard-coded-style grep
- [ ] A-01.8 Protect `main` and `develop`, add CODEOWNERS that matches 3.2

**AC:** a clean clone runs `flutter pub get && flutter test` green · CI runs on every PR · CODEOWNERS auto-requests the right reviewer · no member needs to touch `pubspec.yaml` or `AndroidManifest.xml` for the rest of the project.

#### A-02 Theme system 🔓 `ms1`
- [ ] A-02.1 Light and dark `ColorScheme` from the agreed seed
- [ ] A-02.2 `AppSpacing`, `AppRadii`, `QuizColors` theme extensions (light + dark values)
- [ ] A-02.3 Text theme on the M3 type scale
- [ ] A-02.4 Short `docs/THEME.md`: "how to get a colour/spacing in a widget" (examples written by A)

**AC:** switching mode changes every screen's colours · contrast is readable in both modes · the grep check finds 0 hard-coded colours or text styles in `features/`.

#### A-03 Router, DI, exceptions 🔓 `ms1`
- [ ] A-03.1 `route_names.dart` with every route in 3.7
- [ ] A-03.2 `app_router.dart` assembles `core/game/data/social_routes.dart`, each with placeholder screens
- [ ] A-03.3 `providers.dart` assembles the 4 provider lists, plus a `useFakes` flag
- [ ] A-03.4 `AppException` hierarchy (3.8)

**AC:** every route opens a placeholder · members add routes and providers **only in their own file** · `useFakes=true` runs the whole app with no network.

#### A-04 Responsive + shared widgets 🔓 `ms1`
- [ ] A-04.1 Breakpoint util + `ResponsiveLayout(phone, wide)`
- [ ] A-04.2 `LoadingView`, `ErrorView(retry)`, `EmptyView`, `PrimaryButton`

**AC:** demo screen switches layout on rotation and on a tablet emulator · widgets use theme only · 1 widget test per shared widget 🧪.

#### A-05 Home layout `ms1`
- [ ] A-05.1 Daily challenge card, streak indicator, 4 mode tiles (solo, pass-and-play, challenge, custom pack)
- [ ] A-05.2 Wide layout (2-column grid of tiles)
- [ ] A-05.3 Navigation to setup, packs, leaderboard, profile

**AC:** looks right on phone and tablet in both themes · tiles navigate with the correct `mode` param.

#### A-06 Settings + theme persistence `ms1` 🧪
- [ ] A-06.1 `SettingsRepository` impl (shared_preferences): theme, voice enabled, reminder time
- [ ] A-06.2 `SettingsViewModel` + Settings tab UI (system / light / dark)
- [ ] A-06.3 Unit test: value saved and restored

**AC:** kill the app and relaunch, and the chosen theme is restored.

#### A-07 Env config + Dio client `ms2`
- [ ] A-07.1 `EnvConfig` from `--dart-define=ENV` (dev/prod): baseUrl, timeouts, headers, `enableLogging`
- [ ] A-07.2 Single Dio instance created in DI only
- [ ] A-07.3 VS Code/Android Studio run configs for dev and prod, and the commands go in the README

**AC:** `grep -r "opentdb" lib/features lib/domain` returns nothing · a prod build prints no HTTP logs.

#### A-08 Logging + token interceptors `ms2` 🧪
- [ ] A-08.1 Logging interceptor (dev only)
- [ ] A-08.2 Token store (memory + shared_preferences)
- [ ] A-08.3 Token interceptor: attach on `api.php`, fetch if missing
- [ ] A-08.4 On `response_code` 3 → request a new token; on 4 → reset/new token; **retry once**
- [ ] A-08.5 Tests with mocked HTTP: (a) token attached, (b) code 3 → new token → retried → success, (c) code 4 → reset → success, (d) retries at most once

**AC:** the spec item "token interceptor recovering from an expired token" is covered by a passing test.

#### A-09 Retry + error-mapping interceptors `ms2` 🧪
- [ ] A-09.1 Request-spacing gate (≥ 5 s between OpenTDB calls)
- [ ] A-09.2 Retry with exponential backoff on timeout, 5xx, 429, code 5 (max 3)
- [ ] A-09.3 Error mapping: Dio types + codes 1, 2, 5 → `AppException` with friendly text
- [ ] A-09.4 Tests: backoff timing (use `fake_async`), retry count, each code maps to the right exception

**AC:** 4+ interceptors are registered, in the documented order · all tests pass offline.

#### A-10 TriviaApi + decoding 🔓 `ms2` 🧪
- [ ] A-10.1 `TriviaApi`: `fetchCategories`, `fetchQuestions`, `requestToken`, `resetToken`
- [ ] A-10.2 DTO → `Question`: decode url3986, merge + shuffle options once, `correctIndex`, stable id
- [ ] A-10.3 Fixture JSON (encoded) in `test/fixtures/trivia/`
- [ ] A-10.4 Tests: decoding special characters (`&quot;`, accents, `%` encoded), options count = 4, correct answer is kept

**AC:** "decoding of API responses" is covered · a model never contains encoded text.

#### A-11 TriviaRepository impl ⛔ C-06 `ms2` 🧪
- [ ] A-11.1 Online: fetch → save to cache via `QuestionCacheDao` → return
- [ ] A-11.2 Offline or network error: return `takeUnused` from cache, with a clear `AppException` if the cache is empty
- [ ] A-11.3 Categories cached the same way
- [ ] A-11.4 Tests with mocked API + fake DAO (online, offline, empty cache)

**AC:** turning on airplane mode after one online game still lets you play that category.

#### A-12 Connectivity + sync badge 🔓 `ms2`
- [ ] A-12.1 `ConnectivityService` stream (online/offline)
- [ ] A-12.2 Offline banner widget + Home badge "N scores waiting" (from `watchPendingCount`)

**AC:** the banner appears or disappears within 2 s of toggling airplane mode.

#### A-13 Switch DI to real `ms2`
- [ ] A-13.1 Pair with each owner to swap fake → real provider
- [ ] A-13.2 Keep fakes for tests and `useFakes`

**AC:** the MS2 click-through works on a clean emulator with real services.

#### A-14 / A-16 Auto-test script `final` 🧪
- [ ] A-14.1 `scripts/auto_test.sh` (and/or `auto_test.ps1`): check `adb devices`, build APK, `adb install -r`
- [ ] A-14.2 Run `flutter test` (unit + widget) with output written to `logs/unit_<timestamp>.log`
- [ ] A-16.1 Run `integration_test/` on the emulator (`flutter test integration_test -d <id>` or `flutter drive`), writing to `logs/integration_<timestamp>.log`
- [ ] A-16.2 Capture `adb logcat` during the run into `logs/logcat_<timestamp>.log`
- [ ] A-16.3 Summary at the end: passed/failed counts, plus a non-zero exit code on failure
- [ ] A-16.4 `README_TESTS.md`: prerequisites, emulator setup, one command to run, where logs go

**AC:** on a fresh machine with an emulator running, one command runs everything **without human interaction** and produces logs · this is packaged inside the submission zip.

#### A-15 Home wired `final` ⛔ D-08, C-11
- [ ] Daily challenge = a fixed seed of category + date (decide the rule), streak from profile, pending count badge

**AC:** the daily challenge is the same for all users on the same day.

#### A-17 Error UX + lint sweep `final`
- [ ] Every screen shows loading, error (with retry), and empty states · grep check is clean · theme check on every screen

#### A-DOC 📄
- [ ] Introduction · REST/HTTP protocol analysis of OpenTDB (methods, status vs. body codes, encoding, tokens, rate limit) · lit review refs 1–4 (REST API design, HTTP caching, rate limiting) · architecture diagram (MVVM layers) · test scoreboard from the auto-test log · git activity report + tag screenshots

### 8.2 Member B: Game Engine & Voice

#### B-01 Game models + rules 🔓 `ms1`
- [ ] B-01.1 Field lists for `GameConfig`, `GameSession`, `GameState`, `ScoreBreakdown`
- [ ] B-01.2 `docs/GAME_RULES.md`: points per difficulty, time bonus formula, streak bonus, 50/50 and skip limits, timer seconds, what happens on timeout

**AC:** approved by all 4 · scoring examples in the doc (for example "medium, answered with 6 s left, streak 3 = ?") become test cases later.

#### B-02 Fake trivia repo 🔓 `ms1`
- [ ] 20+ realistic questions across 3 categories in `test/fixtures` + `FakeTriviaRepository`

**AC:** Setup and Question screens show realistic content with `useFakes=true`.

#### B-03 Game Setup layout ⛔ A-02, A-04 `ms1`
- [ ] Category dropdown, difficulty chips, question count slider/field, 2–4 player name fields (pass-and-play only), start button · phone + wide

**AC:** both layouts, both themes · entered names survive rotation.

#### B-04 Question layout `ms1`
- [ ] Question text, 4 options (1 column phone / 2×2 wide), countdown, score, streak, 50/50 + skip buttons, mic/speaker buttons

**AC:** the spec's responsive requirement is visible on rotation.

#### B-05 Results & Review layout `ms1`
- [ ] Final score + breakdown, list of every answer with the correct one + time taken, buttons: play again, challenge a friend, home

**AC:** readable in both themes · works for pass-and-play (per-player results).

#### B-06 Game state machine `ms2` 🧪
- [ ] B-06.1 States + allowed transitions (setup → playing → finished; invalid transitions throw)
- [ ] B-06.2 Tests: every valid transition, invalid transitions rejected, finished after the last question

**AC:** pure Dart, no Flutter imports · 100% branch coverage of the transition function.

#### B-07 Scoring + lifelines `ms2` 🧪
- [ ] B-07.1 Score with time bonus and streak (from GAME_RULES examples)
- [ ] B-07.2 50/50 removes **exactly two wrong** answers, never the correct one (test it in a loop with random seeds)
- [ ] B-07.3 Skip: no points, streak rule as documented
- [ ] B-07.4 Tests for every documented example

**AC:** the spec items "scoring with time bonus and streaks" and "50/50 always removes two wrong answers" are covered.

#### B-08 GameViewModel `ms2` 🧪
- [ ] B-08.1 Deadline-based timer, timeout counts as wrong
- [ ] B-08.2 Answer, next, lifelines, records `MatchAnswer` data (time taken)
- [ ] B-08.3 Provided **above** the route so rotation keeps it
- [ ] B-08.4 VM tests with `fake_async` + fake repo

**AC:** rotate mid-question, and the timer value and score stay the same (manual + widget test).

#### B-09 Game Setup VM ⛔ A-10 `ms2` 🧪
- [ ] Categories from `TriviaRepository` (loading/error states) · `game_validators`: amount 5–50, 2–4 **unique** non-empty names (case-insensitive) · tests

**AC:** invalid input shows an inline error and Start stays disabled.

#### B-10 Save results ⛔ C-08 `ms2`
- [ ] On finish: `MatchRepository.saveMatch` (which enqueues the pending score for registered users) · Results loads by `matchId`

**AC:** after a game, it appears in history even with no internet.

#### B-11 Pass-and-play `ms2` 🧪
- [ ] Turn order, "pass the phone to X" screen (hides the previous answer), per-player score/streak, winner on Results · tests for turn order + tie handling

#### B-12 TTS `final`
- [ ] `VoiceService.speakQuestion` reads the question + "A … B … C … D …" · auto-read toggle from settings · stops on answer or navigation

#### B-13 Speech recognition `final` 🧪
- [ ] Listen button → `speech_to_text` · `answer_parser`: "A", "option B", "c", or the answer text (fuzzy match) → index · tests for the parser with 15+ phrases · permission denied handled

**AC:** answering by voice works on the emulator with host mic enabled · parser tests pass.

#### B-14 Play a challenge ⛔ D-13 `final`
- [ ] Load the exact question set via `ChallengeRepository.getChallenge` · block if already attempted · submit attempt on finish · show compare

#### B-15 Voice commands on main screens `final` 🧪
- [ ] Home: "play solo", "leaderboard" · Setup: "start" · Question: answer by voice · widget tests for Question (phone + wide layouts, 50/50 hides 2 options)

#### B-16 Solo integration test ⛔ B-10, C-11 `final` 🧪 🔓
- [ ] Start solo (fake API) → answer all → Results shown → match in history → 1 pending score queued

**AC:** this is the spec's example integration test, and it passes in the auto-test script.

#### B-DOC 📄 + video
- [ ] UI design chapter (compiler: collect everyone's screenshots in one style) · lit review refs 5–8 (game architecture, timed rounds, fairness) · game engine code description · own test cases · 2-minute video (script approved by all)

### 8.3 Member C: Local Data & Offline

#### C-01 Schema design 🔓 `ms1`
- [ ] C-01.1 ERD of the 8 tables: `players`, `categories`, `cached_questions`, `question_packs`, `pack_questions`, `matches`, `match_answers`, `pending_scores`
- [ ] C-01.2 FKs (match_answers → matches ON DELETE CASCADE, pack_questions → question_packs, …)
- [ ] C-01.3 Indexes: `cached_questions(category_id, used)`, `match_answers(match_id)`, `matches(player_id, finished_at)`, `pending_scores(status)`, unique `pending_scores(score_id)`

**AC:** reviewed by A (cache), B (match_answers fields), D (pending score fields).

#### C-02 Interfaces + fakes 🔓 `ms1`
- [ ] `QuestionCacheDao`, `MatchRepository`, `PendingScoreQueue`, `PackRepository` abstract + in-memory fakes

**AC:** B and D can build Results/Profile with fake history.

#### C-03 / C-04 Packs layouts ⛔ A-02, A-04 `ms1`
- [ ] Packs list (mine + imported, play/edit/share/delete actions) · Editor (title, description, question list, per-question 4 options + correct radio) · Import (enter code)

**AC:** phone + wide (list + detail side by side) · editor text survives rotation.

#### C-05 Database `ms2`
- [ ] Open/create, all tables + indexes, `PRAGMA foreign_keys = ON`, migration version 1

**AC:** a DB inspector shows the 8 tables with FKs and indexes.

#### C-06 Cache DAOs 🔓 `ms2` 🧪
- [ ] players, categories, cached_questions DAOs (upsert, select) · tests with `sqflite_common_ffi`

#### C-07 Match + pack DAOs `ms2` 🧪
- [ ] matches, match_answers, question_packs, pack_questions · tests (cascade delete works)

#### C-08 MatchRepository 🔓 `ms2` 🧪
- [ ] `saveMatch` = one transaction (match + answers + pending score) · history with paging · tests

#### C-09 Offline no-repeat `ms2` 🧪
- [ ] `takeUnused` marks served questions used · resets only that category when exhausted · tests: N cached → N games with no repeat → then repeats are allowed

**AC:** the spec rule "no repeats until all cached questions of that category have been used" is proven by a test.

#### C-10 Encryption `ms2`
- [ ] SQLCipher open with key · key created once and stored in secure storage · close on pause, reopen on resume (if the team chose it) · show proof in the report (pull the DB file with adb; it can't be opened without the key)

#### C-11 Pending queue + sync ⛔ D-10, A-12 `ms2` 🧪
- [ ] `flush()` uploads pending in order via `LeaderboardRepository.submitScore`, marks uploaded, counts attempts · trigger on reconnect + app start + after a match · tests: connection lost mid-flush → retry → **counted once** (fake remote)

**AC:** the spec conflict "a score upload retried after a lost connection must not count twice" is covered by a passing test.

#### C-12 Pack CRUD + validation `final` 🧪
- [ ] `pack_validators`: question text required, 4 **different** non-empty options (trim + case-insensitive), exactly one correct · pack needs at least 5 questions to play · tests

#### C-13 Share/import ⛔ D-14 `final`
- [ ] Share → code shown with a copy button · Import by code → saved locally → playable offline

#### C-14 Stats queries 🔓 `final`
- [ ] Accuracy per category, games per week, average time per answer · single SQL queries using indexes (no loading everything into Dart)

#### C-15 Offline integration test `final` 🧪 🔓
- [ ] Fake API offline → play from cache → pending score exists → go "online" → flush → uploaded once

#### C-DOC 📄
- [ ] DB design chapter (ERD, tables, indexes, why) · conflict strategy chapter (table 5.4, justified) · encryption explanation · lit review refs 9–12 (offline-first, sync, idempotency) · own test cases · Known bugs (compiler)

### 8.4 Member D: Firebase & Social

#### D-01 Firebase + data model 🔓 `ms1`
- [ ] Firebase project on **Spark** (check there's no billing account) · Email/Password + Anonymous enabled · `docs/FIRESTORE.md`: collections `profiles`, `nicknames`, `scores`, `weekly/{weekId}/entries`, `challenges` + `attempts`, `shared_packs`

**AC:** reviewed by C (score fields) and B (challenge question fields).

#### D-02 Config + interfaces 🔓 `ms1`
- [ ] `flutterfire configure` (coordinate with A for the `android/` change) · Auth/Profile/Leaderboard/Challenge/SharedPack interfaces + fakes

#### D-03 / D-04 Splash + Auth layouts `ms1`
- [ ] Animated logo · login / register (nickname, email, password, confirm) / recover / "Continue as guest" · phone + wide (form centred, max width)

#### D-05 / D-06 Leaderboard + Profile layouts `ms1`
- [ ] Global/weekly tabs, "you" row highlighted · Profile tabs: stats (chart placeholder), history, challenges (sent/received), settings (A's widget)

#### D-07 Real auth `ms2` 🧪
- [ ] Sign in, register, reset email, anonymous, sign out · Firebase errors → `AuthException` messages · VM tests with `firebase_auth_mocks`

#### D-08 Profiles + nickname `ms2` 🧪 🔓
- [ ] `profile_validators`: 3–15 chars, allowed characters · uniqueness via `nicknames/{lower}` transaction · tests (too short, too long, taken, available)

**AC:** two emulators can't register the same nickname at the same time.

#### D-09 Splash routing `ms2` 🔓
- [ ] Auth state → home or auth · guest flag available to all VMs

#### D-10 Leaderboards + idempotent submit 🔓 `ms2` 🧪
- [ ] `watchGlobal`, `watchWeekly` (ordered, limited, indexed) · `submitScore` transaction (create `scores/{scoreId}` only if missing; increment totals) · tests with `fake_cloud_firestore`: same `scoreId` twice → counted once

#### D-11 Weekly best `ms2` 🧪
- [ ] ISO `weekId` util (+ tests at year boundaries) · transaction keeps the max · tests: lower score doesn't overwrite

#### D-12 ChallengeRepository `ms2` 🧪
- [ ] Create with **full question copies** · watch incoming/sent · `submitAttempt` fails if an attempt exists · tests

**AC:** the spec conflict "only the first completed attempt counts" is covered.

#### D-13 Challenge UI + compare 🔓 `final` 🧪
- [ ] "Challenge a friend" from Results (pick by nickname) · inbox + detail · `challenge_compare`: winner by points, then correct count, then time; tie handling · tests

**AC:** "challenge result comparison" core logic is covered.

#### D-14 SharedPackRemote 🔓 `final`
- [ ] Upload pack → 6-character code · download by code · tests with fake Firestore

#### D-15 Notifications `final` 🧪
- [ ] Init + Android 13 permission · challenge received + result ready (from listeners) · daily reminder (scheduled, time from settings) · streak ending (scheduled for the evening) · payload → route mapping + tests for the mapper

**AC:** tapping each of the 4 notifications opens the correct screen (cold start and while running).

#### D-16 Charts + history ⛔ C-14 `final`
- [ ] Accuracy per category bar chart, history list → tap opens Results review

#### D-17 Security rules + 2-emulator test `final`
- [ ] Rules from 5.4 · manual test script: emulator 1 challenges emulator 2, emulator 2 plays, emulator 1 gets a result notification

#### D-DOC 📄
- [ ] Survey comparison table (compiler; each member reviews **2 real apps themselves**: features, pros, cons) · lit review refs 13–16 (token sessions, authentication, leaderboard design) · Firebase/social code description · own test cases · Work statement (compiler; each member writes their own paragraph)

---

## 9. Report and deliverables split

| Report section | Writer(s) | Compiler | Due |
|---|---|---|---|
| Introduction | A | A | Day 18 |
| Survey of similar apps | **Each member reviews 2 apps by hand** (8 total) | D | Day 17 |
| Literature review (16 refs, 4 each) | A: REST/HTTP + rate limiting · B: game client–server architecture · C: offline-first + sync · D: tokens/sessions + leaderboards | A | Day 18 |
| REST/HTTP analysis of OpenTDB | A | A | Day 18 |
| UI design + screenshots | Each member for own screens | B | Day 19 |
| Code description + navigation scenarios | Each member for own layer | A | Day 19 |
| Test plan + scoreboard | Each member lists own cases (ID, description, type, expected, result) | A (from auto-test log) | Day 20 |
| Known bugs | Each | C | Day 20 |
| Version control report | A | A | Day 20 |
| Work statement | Each writes own | D | Day 20 |
| 2-minute video | Each records 25 s on own part | B | Day 20 |

Keep each chapter as a separate file in `docs/` (for example `docs/report/04_ui_B.md`). That way report work also avoids conflicts and shows up in each person's commits.

**Final checklist (each member uploads individually to LMS):** report PDF · zipped project folder · `grp_num_std_name.apk` · test package (script + README) · video link inside the report.

---

## 10. Demo-day preparation: what each member must be able to explain

| Member | Be ready to answer |
|---|---|
| A | Why the interceptor order? What happens on response code 4? How does the backoff work and why 5 s? How do dev/prod differ? How is a theme value read in a widget? How does the auto-test script use adb? |
| B | Walk through the state machine. Show the scoring formula on an example. Why does 50/50 never remove the correct answer? Why doesn't rotation reset the timer? How does the voice parser decide "B"? |
| C | Show the ERD and explain each index. How does no-repeat work and reset? Why can't a retried upload count twice? How is the DB encrypted and where is the key? |
| D | Why anonymous auth for guests? How is nickname uniqueness guaranteed under a race? How do you keep only the best weekly score? How do notifications work with no Cloud Functions? Show the security rules. |
| Everyone | MVVM: trace one tap from a view to the data source and back. Why Provider? Which tests did you write and what do they mock? |

Rehearse on Day 21: each member presents for 3 minutes, then the other three ask questions from this table.

---

## 11. Risk list

| Risk | Mitigation |
|---|---|
| OpenTDB rate limit makes tests flaky | All automated tests use the mocked API. Only manual tests hit the real API. |
| Speech recognition fails on the emulator | Enable host microphone in emulator settings. Keep the parser fully unit-tested. Show it on a real phone if needed. |
| SQLCipher + ffi tests mismatch | DAOs depend on the `DatabaseExecutor` interface, so tests use an unencrypted in-memory DB and only the app uses SQLCipher. |
| Someone blocked on a ⛔ dependency | Keep building against the fake implementation. Flag it as `blocker` in stand-up, and the owner prioritises it the same day. |
| Contract change late in the project | `contract-change` PR, all 4 approve, and the person changing it updates the fakes too. |
| Merge conflicts in shared files | Only A edits `pubspec`, `main.dart`, `android/`, router/DI assembly. Everyone else edits their own `*_routes.dart` / `*_providers.dart`. |
| Last-minute commit spike | At least 5 commit days per week per member. Check the GitHub Insights → Contributors graph every Friday. |
