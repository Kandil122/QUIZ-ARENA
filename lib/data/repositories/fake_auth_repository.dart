import 'dart:async';

import '../../domain/models/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'fake_social_stream.dart';

/// In-memory [AuthRepository] for layouts and tests. Owner: Member D.
///
/// Errors are thrown as [StateError] until the shared `AuthException`
/// (A-03, #85) exists; then they switch to it.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? signedInAs}) : _current = signedInAs;

  /// Email (lower-case) → account.
  final Map<String, ({String uid, String password})> _accounts = {};
  final StreamController<void> _changes = StreamController.broadcast();
  AuthUser? _current;
  int _nextId = 1;

  /// Every address a reset email was "sent" to, for tests.
  final List<String> sentPasswordResets = [];

  @override
  AuthUser? get currentUser => _current;

  @override
  Stream<AuthUser?> authStateChanges() =>
      watchValue(_changes.stream, () => _current);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final account = _accounts[_key(email)];
    if (account == null || account.password != password) {
      throw StateError('Wrong email or password.');
    }
    return _setUser(
      AuthUser(uid: account.uid, email: email.trim(), isGuest: false),
    );
  }

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) async {
    if (_accounts.containsKey(_key(email))) {
      throw StateError('An account with this email already exists.');
    }
    if (password.length < 6) {
      throw StateError('Password must be at least 6 characters.');
    }
    final uid = 'fake-user-${_nextId++}';
    _accounts[_key(email)] = (uid: uid, password: password);
    return _setUser(AuthUser(uid: uid, email: email.trim(), isGuest: false));
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    sentPasswordResets.add(email.trim());
  }

  @override
  Future<AuthUser> signInAsGuest() async {
    return _setUser(AuthUser(uid: 'fake-guest-${_nextId++}', isGuest: true));
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _changes.add(null);
  }

  /// Closes the change stream. Call from tests' tearDown.
  Future<void> dispose() => _changes.close();

  AuthUser _setUser(AuthUser user) {
    _current = user;
    _changes.add(null);
    return user;
  }

  String _key(String email) => email.trim().toLowerCase();
}
