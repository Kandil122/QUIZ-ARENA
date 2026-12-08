# lib/app/router/

**Owner:** A (each member owns their own `*_routes.dart`)

`route_names.dart` and `app_router.dart` (A) assemble `core_routes.dart` (A), `game_routes.dart` (B), `data_routes.dart` (C) and `social_routes.dart` (D).

Route names and parameter keys are the shared navigation contract. Keep path construction in `RouteNames`; do not duplicate route strings at call sites. The router starts at Home and redirects `/` there. Home navigation pushes destinations so their app bars can return to the previous page. The profile route embeds `SettingsTab`, and the settings route provides it as a standalone destination. Other registered routes currently resolve to placeholders until their screens are ready.
