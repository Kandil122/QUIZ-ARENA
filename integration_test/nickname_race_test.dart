import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/profile_repository_impl.dart';
import 'package:quiz_arena/firebase_options.dart';

/// Two signed-in clients reserve one nickname at the same moment.
/// Owner: Member D. How to run it: docs/FIREBASE_SETUP.md, section 7.
///
/// Auth and Firestore run in the local Firebase emulators.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The computer running the emulators, seen from the Android emulator.
  const host = '10.0.2.2';
  const password = 'secret1';

  late FirebaseApp otherApp;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    otherApp = await Firebase.initializeApp(
      name: 'other-player',
      options: DefaultFirebaseOptions.currentPlatform,
    );

    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    await FirebaseAuth.instanceFor(app: otherApp).useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseFirestore.instanceFor(app: otherApp)
        .useFirestoreEmulator(host, 8080);
  });

  tearDown(() async {
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instanceFor(app: otherApp).signOut();
  });

  testWidgets('two players cannot take the same nickname at once', (
    tester,
  ) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final nickname = 'R${(stamp % 1000000000000).toString().padLeft(12, '0')}';
    final firstAuth = FirebaseAuth.instance;
    final secondAuth = FirebaseAuth.instanceFor(app: otherApp);

    await firstAuth.createUserWithEmailAndPassword(
      email: 'a$stamp@example.com',
      password: password,
    );
    await secondAuth.createUserWithEmailAndPassword(
      email: 'b$stamp@example.com',
      password: password,
    );

    final first = ProfileRepositoryImpl(FirebaseFirestore.instance);
    final second = ProfileRepositoryImpl(
      FirebaseFirestore.instanceFor(app: otherApp),
    );
    final results = await Future.wait<Object>([
      _take(first, firstAuth.currentUser!.uid, nickname),
      _take(second, secondAuth.currentUser!.uid, nickname),
    ]);

    expect(results.where((result) => result == nickname), hasLength(1));
    expect(results.whereType<Conflict>(), hasLength(1));
    expect(await first.findUidByNickname(nickname), isNotNull);
  });
}

Future<Object> _take(
  ProfileRepositoryImpl repository,
  String uid,
  String nickname,
) async {
  try {
    final profile = await repository.createProfile(
      uid: uid,
      nickname: nickname,
    );
    return profile.nickname;
  } on Conflict catch (error) {
    return error;
  }
}
