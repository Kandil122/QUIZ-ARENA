import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../remote/firebase/auth_error_mapper.dart';

/// [AuthRepository] on Firebase Auth: email accounts and anonymous guests.
/// Owner: Member D.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._auth);

  final FirebaseAuth _auth;

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  // Firebase can repeat the current user when a listener attaches; distinct
  // keeps only real sign-ins and sign-outs.
  @override
  Stream<AuthUser?> authStateChanges() =>
      _auth.authStateChanges().map(_toAuthUser).distinct();

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) => _signIn(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) => _signIn(
    () => _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<AuthUser> signInAsGuest() => _signIn(_auth.signInAnonymously);

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      // An unknown email looks the same as a known one, so this form can't
      // be used to find out who has an account.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> deleteAccount() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
    // The real SDK signs out as part of delete. The test double does not.
    if (_auth.currentUser != null) await _auth.signOut();
  });

  Future<AuthUser> _signIn(Future<UserCredential> Function() action) =>
      _guard(() async => _toAuthUser((await action()).user)!);

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Exception catch (error, stackTrace) {
      Error.throwWithStackTrace(mapAuthError(error), stackTrace);
    }
  }

  static AuthUser? _toAuthUser(User? user) => user == null
      ? null
      : AuthUser(uid: user.uid, email: user.email, isGuest: user.isAnonymous);
}
