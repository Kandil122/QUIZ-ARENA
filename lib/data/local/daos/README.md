# lib/data/local/daos/

**Owner:** C

One DAO per table group. Table DAOs take any `DatabaseExecutor` (the database or a transaction), so a repository can use several inside one transaction. `QuestionCacheDaoImpl` and the repositories take `AppDatabase` and work through `AppDatabase.run`, so they keep working after the database is closed in the background (C-10).

- `player_dao.dart`: `players`
- `category_dao.dart`: `categories`
- `question_cache_dao_impl.dart`: `QuestionCacheDao` on `categories` + `cached_questions` (used by A-11)
- `match_dao.dart`: `matches` (history, per-player totals, games per week)
- `match_answer_dao.dart`: `match_answers` (answers of a match, accuracy per category, average answer time)
- `question_pack_dao.dart`: `question_packs`, loaded with their questions
- `pack_question_dao.dart`: `pack_questions`
- `storage_guard.dart`: turns SQLite errors into `Conflict` / `Storage` exceptions; `inTransaction` joins a repository transaction
