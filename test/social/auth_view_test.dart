import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/features/splash_auth/auth_view_model.dart';

/// The fake, with a switch to keep sign-in requests waiting.
class _SlowAuth extends FakeAuthRepository {
  final pending = Completer<AuthUser>();

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) => pending.future;
}

/// Records what the form submits before passing it on.
class _RecordingViewModel extends AuthViewModel {
  _RecordingViewModel({
    required super.auth,
    required super.profiles,
    required this.submitted,
  });

  final List<AuthFormData> submitted;

  @override
  Future<bool> submit(AuthFormData form) {
    submitted.add(form);
    return super.submit(form);
  }
}

void main() {
  const phone = Size(390, 844);
  const phoneLandscape = Size(844, 390);
  const tablet = Size(1024, 768);

  final submitted = <AuthFormData>[];
  var signedIn = 0;
  late FakeAuthRepository auth;
  late FakeProfileRepository profiles;

  setUp(() {
    submitted.clear();
    signedIn = 0;
    auth = FakeAuthRepository.withSampleAccount();
    profiles = FakeProfileRepository();
  });

  tearDown(() async {
    await auth.dispose();
    await profiles.dispose();
  });

  Widget app({ThemeMode themeMode = ThemeMode.light, AuthViewModel? vm}) {
    return MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: AuthView(
        viewModel:
            vm ??
            _RecordingViewModel(
              auth: auth,
              profiles: profiles,
              submitted: submitted,
            ),
        onSignedIn: () => signedIn++,
      ),
    );
  }

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.enterText(finder, text);
  }

  testWidgets('starts on the login form', (tester) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byKey(const Key('auth-email')), findsOneWidget);
    expect(find.byKey(const Key('auth-password')), findsOneWidget);
    expect(find.byKey(const Key('auth-nickname')), findsNothing);
    expect(find.byKey(const Key('auth-guest')), findsOneWidget);
  });

  testWidgets('login submits the typed email and password', (tester) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await enter(tester, 'auth-email', ' player@example.com ');
    await enter(tester, 'auth-password', 'secret1');
    await tapKey(tester, 'auth-submit');

    expect(submitted, hasLength(1));
    expect(submitted.single.mode, AuthMode.login);
    expect(submitted.single.email, 'player@example.com');
    expect(submitted.single.password, 'secret1');
  });

  testWidgets('login shows field errors and does not submit when empty', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await tapKey(tester, 'auth-submit');

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(submitted, isEmpty);
  });

  testWidgets('register form has nickname, email, password and confirm', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await tapKey(tester, 'auth-switch-mode');
    expect(find.text('Create your account'), findsOneWidget);
    for (final key in <String>[
      'auth-nickname',
      'auth-email',
      'auth-password',
      'auth-confirm-password',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }

    await enter(tester, 'auth-nickname', 'QuizMaster');
    await enter(tester, 'auth-email', 'player@example.com');
    await enter(tester, 'auth-password', 'secret1');
    await enter(tester, 'auth-confirm-password', 'secret2');
    await tapKey(tester, 'auth-submit');
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(submitted, isEmpty);

    await enter(tester, 'auth-confirm-password', 'secret1');
    await tapKey(tester, 'auth-submit');
    expect(submitted.single.mode, AuthMode.register);
    expect(submitted.single.nickname, 'QuizMaster');
  });

  testWidgets('forgot password opens recovery and keeps the email', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await enter(tester, 'auth-email', 'player@example.com');
    await tapKey(tester, 'auth-forgot-password');

    expect(find.text('Reset your password'), findsOneWidget);
    expect(find.byKey(const Key('auth-password')), findsNothing);
    expect(find.byKey(const Key('auth-guest')), findsNothing);
    expect(find.text('player@example.com'), findsOneWidget);

    await tapKey(tester, 'auth-submit');
    expect(submitted.single.mode, AuthMode.recover);
    expect(submitted.single.email, 'player@example.com');

    await tapKey(tester, 'auth-switch-mode');
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('continue as guest signs in as a guest', (tester) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await tapKey(tester, 'auth-guest');
    expect(auth.currentUser?.isGuest, isTrue);
    expect(signedIn, 1);
  });

  testWidgets('typed text and the current form survive rotation', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await tapKey(tester, 'auth-switch-mode');
    await enter(tester, 'auth-nickname', 'QuizMaster');
    await enter(tester, 'auth-email', 'player@example.com');
    await enter(tester, 'auth-password', 'secret1');
    expect(find.byKey(const Key('auth-phone')), findsOneWidget);

    setSize(tester, phoneLandscape);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth-wide')), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);
    expect(find.text('player@example.com'), findsOneWidget);
    expect(find.text('secret1'), findsOneWidget);

    setSize(tester, phone);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auth-phone')), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);
  });

  testWidgets('buttons are disabled while signing in, then it moves on', (
    tester,
  ) async {
    setSize(tester, phone);
    final slow = _SlowAuth();
    addTearDown(slow.dispose);
    final vm = AuthViewModel(auth: slow, profiles: profiles);
    addTearDown(vm.dispose);
    await tester.pumpWidget(app(vm: vm));

    await enter(tester, 'auth-email', 'player@example.com');
    await enter(tester, 'auth-password', 'secret1');
    await tester.ensureVisible(find.byKey(const Key('auth-submit')));
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pump();

    final submit = tester.widget<FilledButton>(
      find.byKey(const Key('auth-submit')),
    );
    expect(submit.onPressed, isNull);
    final guest = find.byKey(const Key('auth-guest'));
    await tester.ensureVisible(guest);
    await tester.tap(guest, warnIfMissed: false);
    expect(slow.currentUser, isNull);
    expect(signedIn, 0);

    slow.pending.complete(const AuthUser(uid: 'u1', isGuest: false));
    await tester.pumpAndSettle();
    expect(signedIn, 1);
  });

  testWidgets('a failed login shows the error and clears it on switching', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await enter(tester, 'auth-email', FakeAuthRepository.sampleEmail);
    await enter(tester, 'auth-password', 'wrong-password');
    await tapKey(tester, 'auth-submit');

    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(signedIn, 0);

    await tapKey(tester, 'auth-switch-mode');
    expect(find.text('Wrong email or password.'), findsNothing);
  });

  testWidgets('recovery confirms on the form and does not sign in', (
    tester,
  ) async {
    setSize(tester, phone);
    await tester.pumpWidget(app());

    await tapKey(tester, 'auth-forgot-password');
    await enter(tester, 'auth-email', 'player@example.com');
    await tapKey(tester, 'auth-submit');

    expect(find.text(AuthViewModel.resetSentMessage), findsOneWidget);
    expect(auth.sentPasswordResets, ['player@example.com']);
    expect(signedIn, 0);
  });

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final size in <Size>[phone, phoneLandscape, tablet]) {
      for (final authMode in AuthMode.values) {
        testWidgets('${authMode.name} renders in ${mode.name} theme at $size', (
          tester,
        ) async {
          setSize(tester, size);
          final vm = AuthViewModel(
            auth: auth,
            profiles: profiles,
            initialMode: authMode,
          );
          addTearDown(vm.dispose);
          await tester.pumpWidget(app(themeMode: mode, vm: vm));
          await tester.pumpAndSettle();

          final wide = size.width >= 600;
          expect(
            find.byKey(Key(wide ? 'auth-wide' : 'auth-phone')),
            findsOneWidget,
          );
          final formWidth = tester
              .getSize(find.byKey(const Key('auth-submit')))
              .width;
          expect(formWidth, lessThanOrEqualTo(AuthView.maxFormWidth));
          expect(
            Theme.of(tester.element(find.byType(AuthView))).brightness,
            mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
