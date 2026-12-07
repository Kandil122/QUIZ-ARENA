# lib/app/di/

**Owner:** A (each member owns their own `*_providers.dart`)

`providers.dart` (A) combines `core_providers.dart` (A), `game_providers.dart` (B), `data_providers.dart` (C) and `social_providers.dart` (D), with a `useFakes` switch.

Each area supplies a `ProviderBindings` value containing its fake and real provider lists. The matching `use*Fakes` flag selects one list for that area independently. Add repository/service bindings to the owning area's file; do not put feature bindings in the shared assembly.
