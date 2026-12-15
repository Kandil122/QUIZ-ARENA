import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/challenge_compare.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/game_result.dart';
import '../../domain/repositories/challenge_repository.dart';

enum ChallengeDetailState { loading, ready, empty, error }

/// One challenge seen by one of its two players. Owner: Member D.
class ChallengeDetailViewModel extends ChangeNotifier {
  ChallengeDetailViewModel({
    required this.challengeId,
    required this.viewerUid,
    required this._challenges,
  });

  final String challengeId;

  /// The signed-in player looking at the challenge.
  final String viewerUid;
  final ChallengeRepository _challenges;

  ChallengeDetailState _state = ChallengeDetailState.loading;
  String? _errorMessage;
  Challenge? _challenge;
  bool _disposed = false;

  ChallengeDetailState get state => _state;
  String? get errorMessage => _errorMessage;
  Challenge get challenge => _challenge!;

  bool get isReceived => challenge.isReceivedBy(viewerUid);
  String get opponentNickname => challenge.opponentNicknameOf(viewerUid);
  GameResult? get myResult => challenge.resultOf(viewerUid);
  GameResult? get opponentResult => challenge.opponentResultOf(viewerUid);

  /// Null until both players have played.
  ChallengeComparison? get comparison => challenge.comparisonFor(viewerUid);

  /// The friend still has to play: show the play button.
  bool get canPlay => isReceived && !challenge.isCompleted;

  Future<void> load() async {
    _state = ChallengeDetailState.loading;
    _errorMessage = null;
    _notify();
    try {
      final found = await _challenges.getChallenge(challengeId);
      if (found == null) {
        _challenge = null;
        _errorMessage = null;
        _state = ChallengeDetailState.empty;
      } else if (found.fromUid != viewerUid && found.toUid != viewerUid) {
        _fail('This challenge belongs to other players.');
      } else {
        _challenge = found;
        _state = ChallengeDetailState.ready;
      }
    } catch (error) {
      _fail(AppException.fromError(error).message);
    }
    _notify();
  }

  void _fail(String message) {
    _errorMessage = message;
    _state = ChallengeDetailState.error;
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
