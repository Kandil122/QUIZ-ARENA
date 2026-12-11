import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_exception.dart';

/// Turns a Firebase Auth failure into an [AppException] whose message the
/// sign-in screen can show as is. Owner: Member D.
///
/// Codes that need no special wording, and errors that are not from
/// Firebase Auth, use the shared [AppException.fromError] mapping.
AppException mapAuthError(Object error) {
  if (error is! FirebaseAuthException) return AppException.fromError(error);

  return switch (error.code) {
    // One message for all of these, so the screen never reveals whether an
    // email has an account.
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'INVALID_LOGIN_CREDENTIALS' ||
    'wrong-password' ||
    'user-not-found' => const Auth('Wrong email or password.'),
    'user-disabled' => const Auth('This account has been disabled.'),
    'operation-not-allowed' || 'admin-restricted-operation' => const Auth(
      'This way of signing in is not available right now.',
    ),
    'email-already-in-use' => const Validation(
      'An account with this email already exists.',
    ),
    'invalid-email' => const Validation('Enter a valid email address.'),
    'weak-password' || 'password-does-not-meet-requirements' =>
      const Validation('That password is too weak. Try a longer one.'),
    'too-many-requests' => const RateLimit(
      'Too many attempts. Please wait a few minutes and try again.',
    ),
    'network-request-failed' ||
    'user-token-expired' ||
    'invalid-user-token' ||
    'user-token-revoked' => AppException.fromError(error),
    _ => const Auth('Something went wrong. Please try again.'),
  };
}
