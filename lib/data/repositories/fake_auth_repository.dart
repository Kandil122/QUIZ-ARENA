import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../domain/models/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'fake_local_data.dart';
import 'fake_social_stream.dart';

/// In-memory [AuthRepository] for layouts and tests. Owner: Member D.
///
/// Failures are thrown as the shared [AppException] types (A-03):
/// [Auth] for a wrong email or password, [Validation] for bad input.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? signedInAs}) : _current = signedInAs;

  /// Signed out, with one sample account that logs in as the sample local
  /// player ([fakeLocalPlayerId], QuizMaster), so the profile, history and
  /// leaderboard show that player's data in the running app.
  factory FakeAuthRepository.withSampleAccount() => FakeAuthRepository()
    .._accounts[sampleEmail] = (
      uid: fakeLocalPlayerId,
      password: samplePassword,
    );

  static const String sampleEmail = 'quizmaster@example.com';
  static const String samplePassword = 'quizarena';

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
      throw const Auth('Wrong email or password.');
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
      throw const Validation('An account with this email already exists.');
    }
    if (password.length < 6) {
      throw const Validation('Password must be at least 6 characters.');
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

  @override
  Future<void> deleteAccount() async {
    final current = _current;
    if (current == null) return;
    _accounts.removeWhere((_, account) => account.uid == current.uid);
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
