import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

/// Who is signed in, for every screen. Owner: Member D.
///
/// [isGuest] is the flag from D-09 (#57). Guests can play, and they never
/// upload a score or send a challenge.
class PlayerSession extends ChangeNotifier {
  PlayerSession(AuthRepository auth) {
    _user = auth.currentUser;
    _subscription = auth.authStateChanges().listen((user) {
      _user = user;
      _ready = true;
      notifyListeners();
    });
  }

  late final StreamSubscription<AuthUser?> _subscription;
  AuthUser? _user;
  bool _ready = false;

  /// True after the first sign-in state arrives. Splash waits for this so a
  /// restored account is not sent to the sign-in screen.
  bool get isReady => _ready;

  AuthUser? get user => _user;
  bool get isSignedIn => _user != null;

  /// True only for "Continue as guest". Signed out is not a guest.
  bool get isGuest => _user?.isGuest ?? false;

  /// Registered players compete. Guests do not upload or challenge.
  bool get canCompete => isSignedIn && !isGuest;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
