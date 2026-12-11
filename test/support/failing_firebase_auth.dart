import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

/// A [MockFirebaseAuth] whose calls fail with [code] until it is set to
/// null. Owner: Member D.
class FailingFirebaseAuth extends MockFirebaseAuth {
  FailingFirebaseAuth(this.code, {super.mockUser});

  String? code;

  Future<T> _orFail<T>(Future<T> Function() call) async {
    final code = this.code;
    if (code != null) {
      throw FirebaseAuthException(code: code, message: 'Raw SDK details');
    }
    return call();
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _orFail(
    () => super.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _orFail(
    () =>
        super.createUserWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<UserCredential> signInAnonymously() =>
      _orFail(() => super.signInAnonymously());

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) => _orFail(() => super.sendPasswordResetEmail(email: email));

  @override
  Future<void> signOut() => _orFail(() => super.signOut());
}
