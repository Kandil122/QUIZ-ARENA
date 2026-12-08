import 'package:flutter/foundation.dart';

/// Which form the authentication screen is showing.
enum AuthMode { login, register, recover }

/// What the player typed, handed to [AuthView.onSubmit].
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

  /// Only filled in for [AuthMode.register].
  final String nickname;
}

/// UI state for the authentication screen. Owner: Member D.
///
/// D-04 covers the layout: switching between the login, register and
/// recover forms. Calling [AuthRepository] and showing its errors is added
/// in D-07 (#55) through [setBusy] and [setError].
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({AuthMode initialMode = AuthMode.login}) : _mode = initialMode;

  AuthMode _mode;
  bool _busy = false;
  String? _errorMessage;

  AuthMode get mode => _mode;
  bool get busy => _busy;
  String? get errorMessage => _errorMessage;

  void showMode(AuthMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _errorMessage = null;
    notifyListeners();
  }

  void setBusy(bool busy) {
    if (busy == _busy) return;
    _busy = busy;
    notifyListeners();
  }

  void setError(String? message) {
    if (message == _errorMessage) return;
    _errorMessage = message;
    notifyListeners();
  }
}
