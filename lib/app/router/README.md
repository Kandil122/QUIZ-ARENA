# lib/app/router/

**Owner:** A (each member owns their own `*_routes.dart`)

`route_names.dart` and `app_router.dart` (A) assemble `core_routes.dart` (A), `game_routes.dart` (B), `data_routes.dart` (C) and `social_routes.dart` (D).

Route names and parameter keys are the shared navigation contract. Keep path construction in `RouteNames`; do not duplicate route strings at call sites. The home route resolves to its feature screen and the settings route embeds `SettingsTab`; the other registered routes currently resolve to placeholders until their screens are ready.
