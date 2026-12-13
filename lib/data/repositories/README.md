# lib/data/repositories/

**Owner:** Owner of each interface

`*_impl.dart` implementations of `domain/repositories/`, plus `fake_*.dart` in-memory fakes.

`TriviaRepositoryImpl` fetches categories and questions from `TriviaApi`,
caches successful responses through `QuestionCacheDao`, and falls back to
cached data when the network is unavailable. `SqliteQuestionCacheDao` stores
that cache in the local database.
