# lib/data/local/daos/

**Owner:** C

One DAO per table group. Each DAO takes the `Database` from `AppDatabase`.

- `player_dao.dart`: `players`
- `category_dao.dart`: `categories`
- `question_cache_dao_impl.dart`: `QuestionCacheDao` on `categories` + `cached_questions` (used by A-11)
- `storage_guard.dart`: turns SQLite errors into `Storage` exceptions
