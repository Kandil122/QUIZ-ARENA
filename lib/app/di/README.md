# lib/app/di/

**Owner:** A (each member owns their own `*_providers.dart`)

`providers.dart` (A) combines `core_providers.dart` (A), `game_providers.dart` (B), `data_providers.dart` (C) and `social_providers.dart` (D), with a `useFakes` switch.

Each area supplies a `ProviderBindings` value containing its fake and real provider lists. The matching `use*Fakes` flag selects one list for that area independently. Add repository/service bindings to the owning area's file; do not put feature bindings in the shared assembly.

`main.dart` selects `AppDependencyConfig.allReal()` for the app. `QuizArenaApp`
defaults to `allFakes()` for tests. The production graph is ordered core →
social → data → game so local sync can use Firebase repositories and trivia can
use the SQLite question cache. The pack repository remains in-memory until its
SQLite implementation is provided.
