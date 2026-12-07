/// The signed-in player as the app sees them. Owner: Member D.
///
/// A small app-level copy of the Firebase user, so view-models never
/// import `firebase_auth`.
class AuthUser {
  const AuthUser({required this.uid, required this.isGuest, this.email});

  /// Firebase Auth uid. Also the id of the player's `profiles` document.
  final String uid;

  /// Null for guests (anonymous sign-in).
  final String? email;

  /// True for "Continue as guest". Guests have no profile and never upload
  /// scores or send challenges (see docs/FIRESTORE.md, Conventions).
  final bool isGuest;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.email == email &&
      other.isGuest == isGuest;

  @override
  int get hashCode => Object.hash(uid, email, isGuest);

  @override
  String toString() => 'AuthUser($uid, guest: $isGuest)';
}
