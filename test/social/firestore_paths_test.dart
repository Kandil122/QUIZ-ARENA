import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';

void main() {
  group('FirestorePaths', () {
    test('builds top-level document paths', () {
      expect(FirestorePaths.profile('u1'), 'profiles/u1');
      expect(FirestorePaths.score('s1'), 'scores/s1');
      expect(FirestorePaths.challenge('c1'), 'challenges/c1');
      expect(FirestorePaths.dailyChallenge('2026-12-07'), 'daily/2026-12-07');
    });

    test('builds sub-collection paths', () {
      expect(
        FirestorePaths.weeklyEntries('2026-W49'),
        'weekly/2026-W49/entries',
      );
      expect(
        FirestorePaths.weeklyEntry('2026-W49', 'u1'),
        'weekly/2026-W49/entries/u1',
      );
      expect(FirestorePaths.attempt('c1', 'u2'), 'challenges/c1/attempts/u2');
    });

    test('nickname paths are trimmed and lower-cased so names stay unique', () {
      expect(FirestorePaths.nickname('Adham'), 'nicknames/adham');
      expect(FirestorePaths.nickname('  ADHAM '), 'nicknames/adham');
    });

    test('share-code paths are trimmed and upper-cased', () {
      expect(FirestorePaths.sharedPack(' ab3k9z '), 'shared_packs/AB3K9Z');
    });
  });
}
