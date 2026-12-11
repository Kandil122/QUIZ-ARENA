import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';

void main() {
  test('a guest cannot compete and a registered player can', () async {
    final auth = FakeAuthRepository();
    final session = PlayerSession(auth);
    addTearDown(session.dispose);
    addTearDown(auth.dispose);
    await auth.authStateChanges().first;

    expect(session.isReady, isTrue);
    expect(session.isSignedIn, isFalse);
    expect(session.isGuest, isFalse);
    expect(session.canCompete, isFalse);

    await auth.signInAsGuest();
    await pumpEventQueue();
    expect(session.isGuest, isTrue);
    expect(session.canCompete, isFalse);

    await auth.register(email: 'player@example.com', password: 'secret1');
    await pumpEventQueue();
    expect(session.isGuest, isFalse);
    expect(session.canCompete, isTrue);
    expect(session.user, isA<AuthUser>());
  });
}
