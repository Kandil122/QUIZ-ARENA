import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/profile_validators.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/profile_repository.dart';

/// Which form the authentication screen is showing.
enum AuthMode { login, register, recover }

/// What the player typed, handed to [AuthViewModel.submit].
@immutable
class AuthFormData {
  const AuthFormData({
    required this.mode,
    required this.email,
    this.password = '',
    this.nickname = '',
  });

  final AuthMode mode;
  final String email;
  final String password;

  /// Only filled in for [AuthMode.register]. Reserved with the profile.
  final String nickname;
}

/// State and actions of the authentication screen. Owner: Member D.
///
/// While a request runs, [busy] is true and further requests are ignored.
/// Failures end up in [errorMessage], ready to show.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._auth,
    required this._profiles,
    AuthMode initialMode = AuthMode.login,
  }) : _mode = initialMode;

  static const String resetSentMessage =
      'If that email has an account, a reset link is on its way.';

  final AuthRepository _auth;
  final ProfileRepository _profiles;
  AuthMode _mode;
  bool _busy = false;
  String? _errorMessage;
  String? _noticeMessage;
  bool _disposed = false;

  AuthMode get mode => _mode;
  bool get busy => _busy;
  String? get errorMessage => _errorMessage;

  /// Good news for the player, such as [resetSentMessage].
  String? get noticeMessage => _noticeMessage;

  void showMode(AuthMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _clearMessages();
    _notify();
  }

  /// Logs in, registers or sends the reset email, depending on the form's
  /// mode. Returns true when the player is signed in afterwards.
  Future<bool> submit(AuthFormData form) => _run(() async {
    switch (form.mode) {
      case AuthMode.login:
        await _auth.signInWithEmail(email: form.email, password: form.password);
        return true;
      case AuthMode.register:
        final nicknameError = ProfileValidators.nickname(form.nickname);
        if (nicknameError != null) throw Validation(nicknameError);
        final user = await _auth.register(
          email: form.email,
          password: form.password,
        );
        try {
          await _profiles.createProfile(uid: user.uid, nickname: form.nickname);
        } catch (_) {
          await _dropNewAccount();
          rethrow;
        }
        return true;
      case AuthMode.recover:
        await _auth.sendPasswordReset(form.email);
        _noticeMessage = resetSentMessage;
        return false;
    }
  });

  /// Returns true when the player is signed in as a guest.
  Future<bool> continueAsGuest() => _run(() async {
    await _auth.signInAsGuest();
    return true;
  });

  Future<bool> _run(Future<bool> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _clearMessages();
    _notify();
    try {
      return await action();
    } catch (error) {
      _errorMessage = AppException.fromError(error).message;
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// Registration already created the auth account. Remove it so a taken
  /// nickname does not leave an account with no profile.
  Future<void> _dropNewAccount() async {
    try {
      await _auth.deleteAccount();
    } on Exception {
      try {
        await _auth.signOut();
      } on Exception {
        // The nickname (or other) error is the one to show.
      }
    }
  }

  void _clearMessages() {
    _errorMessage = null;
    _noticeMessage = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
