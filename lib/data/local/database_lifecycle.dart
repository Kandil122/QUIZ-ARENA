import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_database.dart';

/// Owner: Member C (C-10, #43). Closes the encrypted database while the app
/// is in the background and opens it again on resume.
///
/// * `paused` / `detached`: [AppDatabase.closeWhenIdle], so any save in
///   progress finishes first.
/// * `resumed`: opens the connection again in the background, so the first
///   query after resume does not wait for SQLCipher's key derivation.
///
/// Register it once in `main.dart` with [attach].
class DatabaseLifecycleObserver with WidgetsBindingObserver {
  DatabaseLifecycleObserver(this._database);

  final AppDatabase _database;

  /// Starts listening to app lifecycle changes.
  void attach() => WidgetsBinding.instance.addObserver(this);

  /// Stops listening.
  void detach() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(_database.closeWhenIdle());
      case AppLifecycleState.resumed:
        unawaited(
          _database.database.then<void>(
            (_) {},
            onError: (Object _) {
              // The next real query reports the error.
            },
          ),
        );
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }
}
