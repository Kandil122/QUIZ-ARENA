import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/match.dart';
import '../../domain/models/player_profile.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/question_cache_dao.dart';

enum ProfileTab { stats, history, challenges, settings }

/// One piece of data on the profile screen: still loading, loaded, or
/// failed with a message the screen can show as is.
@immutable
class Loadable<T> {
  const Loadable.loading() : value = null, errorMessage = null, loading = true;

  const Loadable.loaded(T this.value) : errorMessage = null, loading = false;

  const Loadable.failed(String this.errorMessage)
    : value = null,
      loading = false;

  final T? value;
  final String? errorMessage;
  final bool loading;
}

/// Data behind the Profile screen. Owner: Member D.
///
/// - Stats: the player's `profiles/{uid}` document, kept live.
/// - History: their local matches (C's [MatchRepository]), newest first.
/// - Accuracy: their local answers per category, for the chart.
/// - Challenges: sent and received, kept live.
///
/// [uid] is null when nobody is signed in. Guests ([isGuest]) have local
/// history but no profile and no challenges.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this.uid,
    required this.isGuest,
    required this.profiles,
    required this.matches,
    required this.challenges,
    this.categories,
    this.historyLimit = 20,
  }) {
    if (uid == null) return;
    unawaited(loadHistory());
    unawaited(loadAccuracy());
    unawaited(_loadCategoryNames());
    if (!isGuest) {
      _listenProfile();
      listenChallenges();
    }
  }

  final String? uid;
  final bool isGuest;
  final ProfileRepository profiles;
  final MatchRepository matches;
  final ChallengeRepository challenges;

  /// Used only for category names in the history list.
  final QuestionCacheDao? categories;
  final int historyLimit;

  Loadable<PlayerProfile?> _profile = const Loadable.loading();
  Loadable<List<Match>> _history = const Loadable.loading();
  Loadable<List<CategoryAccuracy>> _accuracy = const Loadable.loading();
  Loadable<List<Challenge>> _incoming = const Loadable.loading();
  Loadable<List<Challenge>> _sent = const Loadable.loading();
  Map<int, String> _categoryNames = const {};

  StreamSubscription<PlayerProfile?>? _profileSub;
  StreamSubscription<List<Challenge>>? _incomingSub;
  StreamSubscription<List<Challenge>>? _sentSub;
  bool _disposed = false;

  /// True when there is a registered player with a profile to show.
  bool get hasAccount => uid != null && !isGuest;

  Loadable<PlayerProfile?> get profile => _profile;
  Loadable<List<Match>> get history => _history;

  /// Accuracy per category from C's local stats query (C-14), for the
  /// chart on the stats tab.
  Loadable<List<CategoryAccuracy>> get accuracy => _accuracy;
  Loadable<List<Challenge>> get incoming => _incoming;
  Loadable<List<Challenge>> get sent => _sent;

  /// "Geography", or null when the category is unknown (packs, "any").
  String? categoryName(int? categoryId) =>
      categoryId == null ? null : _categoryNames[categoryId];

  Future<void> loadHistory() async {
    final id = uid;
    if (id == null) return;
    _history = const Loadable.loading();
    _notify();
    try {
      final list = await matches.getHistory(id, limit: historyLimit);
      _history = Loadable.loaded(list);
    } catch (error) {
      _history = Loadable.failed(AppException.fromError(error).message);
    }
    _notify();
  }

  Future<void> loadAccuracy() async {
    final id = uid;
    if (id == null) return;
    _accuracy = const Loadable.loading();
    _notify();
    try {
      final stats = await matches.getAccuracyStats(id);
      _accuracy = Loadable.loaded(
        stats.where((stat) => stat.answered > 0).toList(),
      );
    } catch (error) {
      _accuracy = Loadable.failed(AppException.fromError(error).message);
    }
    _notify();
  }

  /// Subscribes to both challenge lists again, after an error.
  void listenChallenges() {
    final id = uid;
    if (id == null || isGuest) return;
    unawaited(_incomingSub?.cancel());
    unawaited(_sentSub?.cancel());
    _incoming = const Loadable.loading();
    _sent = const Loadable.loading();
    _notify();
    _incomingSub = challenges
        .watchIncoming(id)
        .listen(
          (list) => _setIncoming(Loadable.loaded(list)),
          onError: (Object e) => _setIncoming(_failed(e)),
        );
    _sentSub = challenges
        .watchSent(id)
        .listen(
          (list) => _setSent(Loadable.loaded(list)),
          onError: (Object e) => _setSent(_failed(e)),
        );
  }

  void retryProfile() => _listenProfile();

  void _listenProfile() {
    unawaited(_profileSub?.cancel());
    _profile = const Loadable.loading();
    _notify();
    _profileSub = profiles
        .watchProfile(uid!)
        .listen(
          (value) {
            _profile = Loadable.loaded(value);
            _notify();
          },
          onError: (Object e) {
            _profile = _failed(e);
            _notify();
          },
        );
  }

  Future<void> _loadCategoryNames() async {
    final dao = categories;
    if (dao == null) return;
    try {
      final list = await dao.getCategories();
      _categoryNames = {for (final c in list) c.id: c.name};
      _notify();
    } catch (_) {
      // Names are optional: the history list falls back to the mode name.
    }
  }

  void _setIncoming(Loadable<List<Challenge>> value) {
    _incoming = value;
    _notify();
  }

  void _setSent(Loadable<List<Challenge>> value) {
    _sent = value;
    _notify();
  }

  static Loadable<T> _failed<T>(Object error) =>
      Loadable<T>.failed(AppException.fromError(error).message);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_profileSub?.cancel());
    unawaited(_incomingSub?.cancel());
    unawaited(_sentSub?.cancel());
    super.dispose();
  }
}
