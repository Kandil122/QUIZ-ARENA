import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:uuid/uuid.dart';

import '../../app/session/player_session.dart';
import '../../core/errors/app_exception.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/game_result.dart';
import '../../domain/models/match.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/question.dart';
import '../../domain/models/question_copy.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/pending_score_queue.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../../services/voice/speech_service.dart';
import '../../services/voice/tts_service.dart';
import '../leaderboard_profile/week_id.dart';
import 'game_view_model.dart';
import 'question_screen.dart';
import 'question_voice.dart';

/// The message shown when the result could not be sent at once.
const String challengeOfflineMessage =
    "Your result will upload when you're back online.";

/// Plays a challenge that a friend sent (B-14, #31).
///
/// Steps: load the challenge, check that this player may play it, play the
/// same questions as the friend, then send the result with
/// `submitAttempt`. Without internet the result goes to the pending queue.
class ChallengePlayScreen extends StatefulWidget {
  const ChallengePlayScreen({
    required this.challengeId,
    required this.onToggleTheme,
    this.autoRead = false,
    super.key,
  });

  final String challengeId;
  final ValueChanged<Brightness> onToggleTheme;

  /// True when the "Voice questions" setting is on.
  final bool autoRead;

  @override
  State<ChallengePlayScreen> createState() => _ChallengePlayScreenState();
}

class _ChallengePlayScreenState extends State<ChallengePlayScreen> {
  bool _loading = true;
  String? _error;
  GameViewModel? _game;
  QuestionVoice? _voice;
  Challenge? _challenge;
  String _nickname = 'Player';

  /// Created once, so a retry never counts the attempt twice.
  final String _attemptId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final uid = context.read<PlayerSession>().user?.uid;
    final challenges = context.read<ChallengeRepository>();
    final profiles = context.read<ProfileRepository>();
    try {
      final found = await challenges.getChallenge(widget.challengeId);
      if (found == null) {
        _fail('This challenge no longer exists.');
        return;
      }
      if (uid == null || found.toUid != uid) {
        _fail('This challenge was not sent to you.');
        return;
      }
      if (found.isCompleted) {
        _fail('You have already played this challenge.');
        return;
      }
      final profile = await profiles.getProfile(uid);
      if (profile != null && profile.nickname.trim().isNotEmpty) {
        _nickname = profile.nickname;
      }
      _challenge = found;
      _makeGame(found, uid);
    } catch (error) {
      _fail(AppException.fromError(error).message);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  void _makeGame(Challenge challenge, String uid) {
    if (!mounted) return;
    final game = GameViewModel(
      trivia: context.read<TriviaRepository>(),
      matches: context.read<MatchRepository>(),
      packs: context.read<PackRepository>(),
      profiles: context.read<ProfileRepository>(),
      config: GameConfig(
        mode: GameMode.challenge,
        amount: challenge.questions.length,
        playerNames: <String>[_nickname],
        categoryId: challenge.questions.first.categoryId,
        difficulty: challenge.difficulty,
        challengeId: challenge.challengeId,
      ),
      ownerId: uid,
      canCompete: context.read<PlayerSession>().canCompete,
      fixedQuestions: _toQuestions(challenge.questions),
      onSaved: (match) => unawaited(_sendResult(match)),
    );
    unawaited(game.load());
    _game = game;
    _voice = QuestionVoice(
      tts: context.read<TtsService>(),
      speech: context.read<SpeechService>(),
      game: game,
      autoRead: widget.autoRead,
    );
    setState(() => _loading = false);
  }

  /// Sends the finished game to the challenge. This runs once, when the
  /// game is saved.
  Future<void> _sendResult(Match match) async {
    final challenge = _challenge;
    if (challenge == null) return;
    final challenges = context.read<ChallengeRepository>();
    final queue = context.read<PendingScoreQueue>();
    final messenger = ScaffoldMessenger.of(context);

    final result = GameResult(
      uid: match.playerId,
      nickname: _nickname,
      points: match.points,
      correct: match.correctCount,
      total: match.totalQuestions,
      timeTakenMs: match.finishedAt.difference(match.startedAt).inMilliseconds,
      completedAt: match.finishedAt,
    );

    try {
      await challenges.submitAttempt(
        challengeId: challenge.challengeId,
        attemptId: _attemptId,
        result: result,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Your result was sent.')),
      );
    } on Conflict catch (error) {
      // The challenge was already answered, so there is nothing to retry.
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } on Network {
      await _queueResult(queue, challenge, result, match, messenger);
    } on Timeout {
      await _queueResult(queue, challenge, result, match, messenger);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppException.fromError(error).message)),
      );
    }
  }

  Future<void> _queueResult(
    PendingScoreQueue queue,
    Challenge challenge,
    GameResult result,
    Match match,
    ScaffoldMessengerState messenger,
  ) async {
    await queue.enqueue(
      PendingScore.challengeAttempt(
        attemptId: _attemptId,
        challengeId: challenge.challengeId,
        result: result,
        weekId: isoWeekId(match.finishedAt),
        matchId: match.id,
      ),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text(challengeOfflineMessage)),
    );
  }

  @override
  void dispose() {
    _voice?.dispose();
    _game?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: LoadingStateWidget(
          key: Key('challenge-play-loading'),
          message: 'Loading challenge...',
        ),
      );
    }
    final error = _error;
    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Challenge')),
        body: ErrorStateWidget(
          key: const Key('challenge-play-error'),
          message: error,
          onRetry: () => unawaited(_load()),
        ),
      );
    }
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<GameViewModel>.value(value: _game!),
        ChangeNotifierProvider<QuestionVoice>.value(value: _voice!),
      ],
      child: QuestionScreen(onToggleTheme: widget.onToggleTheme, voice: _voice),
    );
  }
}

/// Turns the questions saved in a challenge into normal questions.
List<Question> _toQuestions(List<QuestionCopy> copies) {
  final questions = <Question>[];
  for (final copy in copies) {
    questions.add(
      Question(
        id: copy.id,
        categoryId: copy.categoryId ?? 0,
        difficulty: copy.difficulty ?? 'medium',
        text: copy.text,
        options: copy.options,
        correctIndex: copy.correctIndex,
        source: QuestionSource.pack,
      ),
    );
  }
  return questions;
}
