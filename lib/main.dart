import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/settings/settings_repository.dart';
import 'firebase_options.dart';

/// Entry point. Owner: Member A.
///
/// Later steps add environment config (A-07), the encrypted database (C-05)
/// and dependency injection (A-03) here.
/// No feature code belongs in this file.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // D-02 (#50): connect to the Firebase project before the first frame,
  // so Auth and Firestore are ready when the splash screen checks sign-in.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final preferences = await SharedPreferences.getInstance();
  runApp(
    QuizArenaApp(
      settingsRepository: SharedPreferencesSettingsRepository(preferences),
    ),
  );
}
