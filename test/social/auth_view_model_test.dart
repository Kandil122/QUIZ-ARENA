import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/auth_repository_impl.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/features/splash_auth/auth_view_model.dart';

import '../support/failing_firebase_auth.dart';

/// The view model on the real repository, with firebase_auth_mocks as the
/// Firebase SDK.
void main() {
  const email = 'player@example.com';
  const login = AuthFormData(
    mode: AuthMode.login,
    email: email,
    password: 'secret1',
  );
  const register = AuthFormData(
    mode: AuthMode.register,
    email: email,
    password: 'secret1',
    nickname: 'QuizMaster',
  );
  const recover = AuthFormData(mode: AuthMode.recover, email: email);

  late FailingFirebaseAuth firebase;
  late AuthRepositoryImpl repository;
  late FakeProfileRepository profiles;
  late AuthViewModel vm;

  setUp(() {
    firebase = FailingFirebaseAuth(
      null,
      mockUser: MockUser(uid: 'u1', email: email),
    );
    repository = AuthRepositoryImpl(firebase);
    profiles = FakeProfileRepository();
    vm = AuthViewModel(auth: repository, profiles: profiles);
  });

  tearDown(() => profiles.dispose());

  test('login signs the player in', () async {
    expect(await vm.submit(login), isTrue);

    expect(repository.currentUser?.uid, 'u1');
    expect(vm.errorMessage, isNull);
    expect(vm.busy, isFalse);
  });

  test('register creates the account, the profile and signs in', () async {
    expect(await vm.submit(register), isTrue);

    expect(repository.currentUser?.email, email);
    expect(repository.currentUser?.isGuest, isFalse);
    expect(
      (await profiles.getProfile(repository.currentUser!.uid))?.nickname,
      'QuizMaster',
    );
  });

  test(
    'a taken nickname is explained and the new account is removed',
    () async {
      await profiles.createProfile(uid: 'someone', nickname: 'QuizMaster');

      expect(await vm.submit(register), isFalse);

      expect(vm.errorMessage, 'The nickname "QuizMaster" is already taken.');
      expect(repository.currentUser, isNull);
      expect(profiles.all.map((profile) => profile.uid), ['someone']);
    },
  );

  test('a nickname that is too short never creates an account', () async {
    expect(
      await vm.submit(
        const AuthFormData(
          mode: AuthMode.register,
          email: email,
          password: 'secret1',
          nickname: 'ab',
        ),
      ),
      isFalse,
    );

    expect(vm.errorMessage, contains('3 to 15'));
    expect(repository.currentUser, isNull);
  });

  test('guest signs in anonymously', () async {
    // Without a preset email account, which the mock would sign in instead.
    repository = AuthRepositoryImpl(FailingFirebaseAuth(null));
    vm = AuthViewModel(auth: repository, profiles: profiles);

    expect(await vm.continueAsGuest(), isTrue);

    expect(repository.currentUser?.isGuest, isTrue);
  });

  test('recover confirms without signing in', () async {
    expect(await vm.submit(recover), isFalse);

    expect(vm.noticeMessage, AuthViewModel.resetSentMessage);
    expect(vm.errorMessage, isNull);
    expect(repository.currentUser, isNull);
  });

  final failures = <(String, String, AuthFormData)>[
    ('invalid-credential', 'Wrong email or password.', login),
    (
      'email-already-in-use',
      'An account with this email already exists.',
      register,
    ),
    (
      'network-request-failed',
      'Check your internet connection and try again.',
      recover,
    ),
  ];
  for (final (code, message, form) in failures) {
    test('${form.mode.name}: $code shows "$message"', () async {
      firebase.code = code;

      expect(await vm.submit(form), isFalse);

      expect(vm.errorMessage, message);
      expect(vm.noticeMessage, isNull);
      expect(vm.busy, isFalse);
      expect(repository.currentUser, isNull);
    });
  }

  test('a guest failure is shown too', () async {
    firebase.code = 'too-many-requests';

    expect(await vm.continueAsGuest(), isFalse);
    expect(vm.errorMessage, contains('Too many attempts'));
  });

  test('the next attempt and switching forms clear the old message', () async {
    firebase.code = 'invalid-credential';
    await vm.submit(login);
    vm.showMode(AuthMode.register);
    expect(vm.errorMessage, isNull);

    await vm.submit(login);
    expect(vm.errorMessage, isNotNull);
    firebase.code = null;
    final retry = vm.submit(login);
    expect(vm.errorMessage, isNull);
    expect(await retry, isTrue);
  });

  test('is busy during a request and ignores a second one', () async {
    final busyStates = <bool>[];
    vm.addListener(() => busyStates.add(vm.busy));

    final first = vm.submit(login);
    expect(vm.busy, isTrue);
    expect(await vm.continueAsGuest(), isFalse);
    expect(await first, isTrue);

    expect(repository.currentUser?.isGuest, isFalse);
    expect(busyStates, <bool>[true, false]);
  });

  test('closing the screen during a request is safe', () async {
    final pending = vm.submit(login);
    vm.dispose();

    await expectLater(pending, completes);
  });
}
