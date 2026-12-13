import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/di/providers.dart';
import 'core/config/env_config.dart';
import 'core/settings/settings_repository.dart';
import 'data/local/app_database.dart';
import 'data/local/database_lifecycle.dart';
import 'firebase_options.dart';

/// Entry point. Owner: Member A.
///
/// Environment configuration is read here; dependencies are assembled by DI.
/// No feature code belongs in this file.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // D-02 (#50): initialize Firebase before building routes that use auth and
  // Firestore.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // C-05 (#38): open the local SQLite database so migration v1 creates all
  // tables and indexes on first launch. C-10 (#43): it is encrypted with a
  // key from secure storage and closed while the app is in the background.
  await AppDatabase.instance.database;
  DatabaseLifecycleObserver(AppDatabase.instance).attach();

  final preferences = await SharedPreferences.getInstance();
  runApp(
    QuizArenaApp(
      settingsRepository: SharedPreferencesSettingsRepository(preferences),
      //dependencyConfig: const AppDependencyConfig(useCoreFakes: false),
      envConfig: EnvConfig.fromEnvironment(),
    ),
  );
}
