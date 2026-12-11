import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/data/repositories/auth_repository_impl.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/features/splash_auth/auth_view_model.dart';
import 'package:quiz_arena/firebase_options.dart';

/// Sign-in flows on a device, through the real screens and the real Firebase
/// SDK. Owner: Member D. How to run it: docs/FIREBASE_SETUP.md, section 6.
///
/// Firebase Auth runs in the local Firebase emulator, so no test accounts
/// reach the live project. Everything but sign-in uses the app's fakes.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The computer running the Firebase emulator, seen from the Android one.
  const host = '10.0.2.2';
  const port = 9099;
  const password = 'secret1';
  final projectId = DefaultFirebaseOptions.currentPlatform.projectId;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(host, port);
  });

  setUp(() => FirebaseAuth.instance.signOut());

  String newEmail() =>
      'player${DateTime.now().microsecondsSinceEpoch}@example.com';

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) fail('Not found: $finder');
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openApp(WidgetTester tester) async {
    await tester.pumpWidget(
      QuizArenaApp(
        key: UniqueKey(),
        settingsRepository: InMemorySettingsRepository(),
        dependencyConfig: AppDependencyConfig(
          // Added after the fakes, so it replaces the fake sign-in.
          socialBindings: ProviderBindings(
            fakes: [
              Provider<AuthRepository>(
                create: (_) => AuthRepositoryImpl(FirebaseAuth.instance),
              ),
            ],
            real: const [],
          ),
        ),
      ),
    );
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await waitFor(tester, finder);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    final finder = find.byKey(Key(key));
    await waitFor(tester, finder);
    await tester.ensureVisible(finder);
    await tester.enterText(finder, text);
  }

  Future<void> logIn(WidgetTester tester, String email, String password) async {
    await enter(tester, 'auth-email', email);
    await enter(tester, 'auth-password', password);
    await tapKey(tester, 'auth-submit');
  }

  Future<void> register(WidgetTester tester, String email) async {
    await tapKey(tester, 'auth-switch-mode');
    await enter(tester, 'auth-nickname', 'Tester');
    await enter(tester, 'auth-email', email);
    await enter(tester, 'auth-password', password);
    await enter(tester, 'auth-confirm-password', password);
    await tapKey(tester, 'auth-submit');
  }

  Future<void> signOut(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Profile'));
    await tapKey(tester, 'profile-tab-settings');
    await tapKey(tester, 'profile-sign-out');
    await waitFor(tester, find.byType(AuthView));
  }

  /// The code from the newest reset email, which the Firebase emulator
  /// keeps instead of sending it.
  Future<String> resetCodeFor(String email) async {
    final client = HttpClient();
    try {
      final request = await client.get(
        host,
        port,
        '/emulator/v1/projects/$projectId/oobCodes',
      );
      final response = await request.close();
      final body = jsonDecode(await response.transform(utf8.decoder).join());
      final codes = (body as Map<String, dynamic>)['oobCodes'] as List<dynamic>;
      final code = codes.cast<Map<String, dynamic>>().lastWhere(
        (code) =>
            code['email'] == email && code['requestType'] == 'PASSWORD_RESET',
      );
      return code['oobCode'] as String;
    } finally {
      client.close();
    }
  }

  final home = find.text('Choose a game mode');

  testWidgets('register, stay signed in, sign out, log in', (tester) async {
    final email = newEmail();
    await openApp(tester);
    await register(tester, email);
    await waitFor(tester, home);
    expect(FirebaseAuth.instance.currentUser?.email, email);

    await openApp(tester);
    await waitFor(tester, home);

    await signOut(tester);
    expect(FirebaseAuth.instance.currentUser, isNull);

    await logIn(tester, email, 'wrong-password');
    await waitFor(tester, find.text('Wrong email or password.'));
    await logIn(tester, email, password);
    await waitFor(tester, home);
  });

  testWidgets('registering a used email explains the problem', (tester) async {
    final email = newEmail();
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await FirebaseAuth.instance.signOut();

    await openApp(tester);
    await register(tester, email);
    await waitFor(
      tester,
      find.text('An account with this email already exists.'),
    );
    expect(FirebaseAuth.instance.currentUser, isNull);
  });

  testWidgets('a reset password replaces the old one', (tester) async {
    final email = newEmail();
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await FirebaseAuth.instance.signOut();

    await openApp(tester);
    await tapKey(tester, 'auth-forgot-password');
    await enter(tester, 'auth-email', email);
    await tapKey(tester, 'auth-submit');
    await waitFor(tester, find.text(AuthViewModel.resetSentMessage));

    // What the link in the email does.
    await FirebaseAuth.instance.confirmPasswordReset(
      code: await resetCodeFor(email),
      newPassword: 'new-secret',
    );

    await tapKey(tester, 'auth-switch-mode');
    await logIn(tester, email, 'new-secret');
    await waitFor(tester, home);
  });

  testWidgets('a reset for an unknown email looks the same', (tester) async {
    await openApp(tester);
    await tapKey(tester, 'auth-forgot-password');
    await enter(tester, 'auth-email', newEmail());
    await tapKey(tester, 'auth-submit');
    await waitFor(tester, find.text(AuthViewModel.resetSentMessage));
  });

  testWidgets('a guest signs in, then creates an account', (tester) async {
    await openApp(tester);
    await tapKey(tester, 'auth-guest');
    await waitFor(tester, home);
    expect(FirebaseAuth.instance.currentUser?.isAnonymous, isTrue);

    final email = newEmail();
    await tester.tap(find.byTooltip('Profile'));
    await tapKey(tester, 'profile-tab-settings');
    await tapKey(tester, 'profile-create-account');
    await register(tester, email);
    await waitFor(tester, home);
    expect(FirebaseAuth.instance.currentUser?.isAnonymous, isFalse);
    expect(FirebaseAuth.instance.currentUser?.email, email);
  });
}
