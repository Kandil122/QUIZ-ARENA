import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/remote/firebase/auth_error_mapper.dart';
import 'package:quiz_arena/data/repositories/auth_repository_impl.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';

import '../support/failing_firebase_auth.dart';

void main() {
  group('AuthRepositoryImpl', () {
    test('signs in with email', () async {
      final repository = AuthRepositoryImpl(
        MockFirebaseAuth(
          mockUser: MockUser(uid: 'u1', email: 'player@example.com'),
        ),
      );
      expect(repository.currentUser, isNull);

      final user = await repository.signInWithEmail(
        email: 'player@example.com',
        password: 'secret1',
      );

      expect(
        user,
        const AuthUser(uid: 'u1', email: 'player@example.com', isGuest: false),
      );
      expect(repository.currentUser, user);
    });

    test('registers with a trimmed email', () async {
      final repository = AuthRepositoryImpl(MockFirebaseAuth());

      final user = await repository.register(
        email: ' new@example.com ',
        password: 'secret1',
      );

      expect(user.email, 'new@example.com');
      expect(user.isGuest, isFalse);
      expect(repository.currentUser, user);
    });

    test('signs in as a guest', () async {
      final repository = AuthRepositoryImpl(MockFirebaseAuth());

      final user = await repository.signInAsGuest();

      expect(user.isGuest, isTrue);
      expect(user.email, isNull);
    });

    test('emits sign-ins and sign-outs', () async {
      final repository = AuthRepositoryImpl(
        MockFirebaseAuth(
          mockUser: MockUser(uid: 'u1', email: 'player@example.com'),
        ),
      );
      expect(
        repository.authStateChanges().map((user) => user?.uid),
        emitsInOrder(<Object?>[null, 'u1', null]),
      );
      await pumpEventQueue();

      await repository.signInWithEmail(
        email: 'player@example.com',
        password: 'secret1',
      );
      await repository.signOut();

      expect(repository.currentUser, isNull);
    });

    test('every call turns a Firebase error into an AppException', () async {
      final repository = AuthRepositoryImpl(
        FailingFirebaseAuth('network-request-failed'),
      );
      final calls = <String, Future<Object?> Function()>{
        'signInWithEmail': () =>
            repository.signInWithEmail(email: 'a@b.co', password: 'secret1'),
        'register': () =>
            repository.register(email: 'a@b.co', password: 'secret1'),
        'sendPasswordReset': () => repository.sendPasswordReset('a@b.co'),
        'signInAsGuest': repository.signInAsGuest,
        'signOut': repository.signOut,
      };
      for (final MapEntry(:key, :value) in calls.entries) {
        await expectLater(value(), throwsA(isA<Network>()), reason: key);
      }
    });

    test('a reset for an unknown email does not reveal that', () async {
      final repository = AuthRepositoryImpl(
        FailingFirebaseAuth('user-not-found'),
      );

      await expectLater(
        repository.sendPasswordReset('nobody@example.com'),
        completes,
      );
    });
  });

  group('mapAuthError', () {
    AppException map(String code) => mapAuthError(
      FirebaseAuthException(code: code, message: 'Raw SDK details'),
    );

    for (final code in <String>[
      'invalid-credential',
      'wrong-password',
      'user-not-found',
    ]) {
      test('$code does not reveal which part was wrong', () {
        expect(map(code), isA<Auth>());
        expect(map(code).message, 'Wrong email or password.');
      });
    }

    final expected = <String, (TypeMatcher<AppException>, String)>{
      'email-already-in-use': (isA<Validation>(), 'already exists'),
      'invalid-email': (isA<Validation>(), 'valid email'),
      'weak-password': (isA<Validation>(), 'too weak'),
      'user-disabled': (isA<Auth>(), 'disabled'),
      'operation-not-allowed': (isA<Auth>(), 'not available'),
      'too-many-requests': (isA<RateLimit>(), 'Too many attempts'),
      'network-request-failed': (isA<Network>(), 'internet connection'),
      'user-token-expired': (isA<Token>(), 'sign in again'),
      'some-new-code': (isA<Auth>(), 'try again'),
    };
    for (final MapEntry(key: code, value: (type, text)) in expected.entries) {
      test('$code has a friendly message', () {
        expect(map(code), type);
        expect(map(code).message, contains(text));
        expect(map(code).message, isNot(contains('Raw SDK details')));
      });
    }

    test('other errors use the shared mapping', () {
      expect(mapAuthError(const Conflict()), isA<Conflict>());
      expect(mapAuthError(StateError('boom')), isA<Server>());
    });
  });
}
