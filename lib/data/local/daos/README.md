# lib/data/local/daos/

**Owner:** C

One DAO per table group. Each DAO takes the `Database` from `AppDatabase`; the C-07 DAOs take any `DatabaseExecutor`, so a repository can use them inside one transaction.

- `player_dao.dart`: `players`
- `category_dao.dart`: `categories`
- `question_cache_dao_impl.dart`: `QuestionCacheDao` on `categories` + `cached_questions` (used by A-11)
- `match_dao.dart`: `matches` (history, per-player totals)
- `match_answer_dao.dart`: `match_answers` (answers of a match, accuracy per category)
- `question_pack_dao.dart`: `question_packs`, loaded with their questions
- `pack_question_dao.dart`: `pack_questions`
- `storage_guard.dart`: turns SQLite errors into `Conflict` / `Storage` exceptions; `inTransaction` joins a repository transaction
