import '../models/auth_user.dart';

/// Sign-in, registration, password reset and guest mode. Owner: Member D.
///
/// Implemented with Firebase Auth in D-07 (#55). Failures are thrown as
/// the shared `AppException` types (`Auth`, `Validation`, `Network`, ...),
/// with a message the screen can show as is.
abstract interface class AuthRepository {
  /// Emits the current user at once, then every sign-in and sign-out.
  /// Null means signed out.
  Stream<AuthUser?> authStateChanges();

  /// The signed-in user right now, or null.
  AuthUser? get currentUser;

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates the Firebase account only. The profile and nickname are
  /// created afterwards by [ProfileRepository.createProfile].
  Future<AuthUser> register({required String email, required String password});

  /// Sends Firebase's password reset email.
  Future<void> sendPasswordReset(String email);

  /// "Continue as guest": anonymous sign-in, no profile.
  Future<AuthUser> signInAsGuest();

  Future<void> signOut();

  /// Deletes the signed-in account. Registration calls this when the
  /// nickname cannot be reserved, so the email can be used again.
  Future<void> deleteAccount();
}
