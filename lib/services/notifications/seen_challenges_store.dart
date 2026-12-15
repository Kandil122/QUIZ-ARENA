import 'package:shared_preferences/shared_preferences.dart';

/// Challenges a player was already told about. Owner: Member D.
class SeenChallenges {
  SeenChallenges({Set<String>? received, Set<String>? results})
    : received = received ?? <String>{},
      results = results ?? <String>{};

  /// Incoming challenges already notified (or there before the first run).
  final Set<String> received;

  /// Sent challenges whose result was already notified.
  final Set<String> results;
}

/// Keeps [SeenChallenges] between app runs, so a challenge that arrived
/// while the app was closed is announced on the next start, once.
abstract interface class SeenChallengesStore {
  /// Null the first time this player uses notifications on this phone.
  Future<SeenChallenges?> load(String uid);

  Future<void> save(String uid, SeenChallenges seen);
}

class InMemorySeenChallengesStore implements SeenChallengesStore {
  final Map<String, SeenChallenges> _byUid = {};

  @override
  Future<SeenChallenges?> load(String uid) async {
    final seen = _byUid[uid];
    if (seen == null) return null;
    return SeenChallenges(
      received: {...seen.received},
      results: {...seen.results},
    );
  }

  @override
  Future<void> save(String uid, SeenChallenges seen) async {
    _byUid[uid] = SeenChallenges(
      received: {...seen.received},
      results: {...seen.results},
    );
  }
}

class SharedPreferencesSeenChallengesStore implements SeenChallengesStore {
  SharedPreferencesSeenChallengesStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static String _key(String uid, String list) =>
      'notifications.seen.$uid.$list';

  @override
  Future<SeenChallenges?> load(String uid) async {
    final received = await _preferences.getStringList(_key(uid, 'received'));
    final results = await _preferences.getStringList(_key(uid, 'results'));
    if (received == null && results == null) return null;
    return SeenChallenges(received: {...?received}, results: {...?results});
  }

  @override
  Future<void> save(String uid, SeenChallenges seen) async {
    await _preferences.setStringList(
      _key(uid, 'received'),
      seen.received.toList(),
    );
    await _preferences.setStringList(
      _key(uid, 'results'),
      seen.results.toList(),
    );
  }
}
