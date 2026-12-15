import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/profile_validators.dart';
import '../../domain/models/challenge.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/question_cache_dao.dart';
import 'challenge_builder.dart';

enum SendChallengeStatus { idle, sending, sent, error }

/// "Challenge a friend" on the Results screen. Owner: Member D.
///
/// The friend is picked by nickname, looked up in `nicknames/{lower}`.
/// The challenge stores the exact questions of the finished game.
class SendChallengeViewModel extends ChangeNotifier {
  SendChallengeViewModel({
    required this.matchId,
    required this.uid,
    required this._profiles,
    required this._challenges,
    required this._matches,
    this._categories,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final String matchId;

  /// The signed-in challenger.
  final String uid;
  final ProfileRepository _profiles;
  final ChallengeRepository _challenges;
  final MatchRepository _matches;
  final QuestionCacheDao? _categories;
  final DateTime Function() _clock;
  final String Function() _newId;

  final TextEditingController nickname = TextEditingController();

  SendChallengeStatus _status = SendChallengeStatus.idle;
  String? _errorMessage;
  Challenge? _sent;
  bool _disposed = false;

  SendChallengeStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isSending => _status == SendChallengeStatus.sending;

  /// The challenge after a successful [send].
  Challenge? get sent => _sent;

  /// Sends the challenge. Returns it, or null when it failed and
  /// [errorMessage] says why.
  Future<Challenge?> send() async {
    if (isSending || _status == SendChallengeStatus.sent) return _sent;
    final typed = nickname.text.trim();
    final invalid = ProfileValidators.nickname(typed);
    if (invalid != null) return _fail(invalid);

    _status = SendChallengeStatus.sending;
    _errorMessage = null;
    _notify();
    try {
      final me = await _profiles.getProfile(uid);
      if (me == null) {
        return _fail('Create an account to challenge your friends.');
      }
      if (typed.toLowerCase() == me.nickname.toLowerCase()) {
        return _fail("You can't challenge yourself.");
      }
      final friendUid = await _profiles.findUidByNickname(typed);
      if (friendUid == null) return _fail('No player is called "$typed".');
      if (friendUid == uid) return _fail("You can't challenge yourself.");
      final friend = await _profiles.getProfile(friendUid);

      final detail = await _matches.getMatchDetail(matchId);
      if (detail == null) return _fail('This game could not be found.');
      if (!ChallengeBuilder.canChallenge(detail.match)) {
        return _fail('This game cannot be sent as a challenge.');
      }

      final challenge = ChallengeBuilder.fromMatch(
        detail: detail,
        challengeId: _newId(),
        fromNickname: me.nickname,
        toUid: friendUid,
        toNickname: friend?.nickname ?? typed,
        categoryName: await _categoryName(detail.match.categoryId),
        now: _clock(),
      );
      await _challenges.createChallenge(challenge);
      _sent = challenge;
      _status = SendChallengeStatus.sent;
      _notify();
      return challenge;
    } catch (error) {
      return _fail(AppException.fromError(error).message);
    }
  }

  Future<String?> _categoryName(int? categoryId) async {
    final dao = _categories;
    if (categoryId == null || dao == null) return null;
    try {
      final categories = await dao.getCategories();
      for (final category in categories) {
        if (category.id == categoryId) return category.name;
      }
    } catch (_) {
      // The name is only for display; the challenge works without it.
    }
    return null;
  }

  Challenge? _fail(String message) {
    _status = SendChallengeStatus.error;
    _errorMessage = message;
    _notify();
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    nickname.dispose();
    super.dispose();
  }
}
