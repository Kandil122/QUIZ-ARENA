import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/router/route_names.dart';
import '../../app/session/player_session.dart';
import '../../core/errors/app_exception.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/daily_challenge.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/repositories/daily_challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../../services/notifications/reminder_scheduler.dart';
import '../../services/voice/speech_service.dart';
import '../../services/voice/tts_service.dart';
import 'game_view_model.dart';
import 'question_screen.dart';
import 'question_voice.dart';

/// Shown when today's challenge was already played.
const String dailyPlayedTitle = "You've played today's challenge";
const String dailyPlayedMessage =
    'Nice work! A new set of questions arrives tomorrow. '
    'Come back then to keep your streak going.';

/// Shown when the set was never loaded and the phone is offline.
const String dailyOfflineMessage =
    "Connect to the internet once to load today's challenge. "
    'After that it plays offline.';

/// Plays the daily challenge from the Home card (C-16, #123).
///
/// Steps: check that [ownerId] has not played today, load today's shared
/// set, then play exactly those questions. The finished game is saved like
/// any other game with mode `daily`, which queues its score (C-11).
class DailyChallengeScreen extends StatefulWidget {
  const DailyChallengeScreen({
    required this.ownerId,
    required this.onToggleTheme,
    this.autoRead = false,
    super.key,
  });

  /// The player who owns this phone (Firebase uid, or the local id when
  /// nobody is signed in).
  final String ownerId;
  final ValueChanged<Brightness> onToggleTheme;

  /// True when the "Voice questions" setting is on.
  final bool autoRead;

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

enum _DailyState { loading, played, error, ready }

class _DailyChallengeScreenState extends State<DailyChallengeScreen> {
  _DailyState _state = _DailyState.loading;
  String? _error;
  GameViewModel? _game;
  QuestionVoice? _voice;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final daily = context.read<DailyChallengeRepository>();
    final session = context.read<PlayerSession>();
    final profiles = context.read<ProfileRepository>();
    _setState(_DailyState.loading);
    try {
      if (await daily.hasPlayedToday(widget.ownerId)) {
        _setState(_DailyState.played);
        return;
      }
      final challenge = await daily.getToday();
      var name = 'Player 1';
      if (session.canCompete) {
        try {
          final profile = await profiles.getProfile(widget.ownerId);
          if (profile != null && profile.nickname.trim().isNotEmpty) {
            name = profile.nickname;
          }
        } on AppException {
          // Only the label of the player; the game can still start.
        }
      }
      _start(challenge, name, canCompete: session.canCompete);
    } on Network {
      _fail(dailyOfflineMessage);
    } on Timeout {
      _fail(dailyOfflineMessage);
    } catch (error) {
      _fail(AppException.fromError(error).message);
    }
  }

  void _start(
    DailyChallenge challenge,
    String playerName, {
    required bool canCompete,
  }) {
    if (!mounted) return;
    final reminders = context.read<ReminderScheduler?>();
    final uid = canCompete ? widget.ownerId : null;
    final questions = challenge.toQuestions();
    final game = GameViewModel(
      trivia: context.read<TriviaRepository>(),
      matches: context.read<MatchRepository>(),
      packs: context.read<PackRepository>(),
      profiles: context.read<ProfileRepository>(),
      config: GameConfig(
        mode: GameMode.daily,
        amount: questions.length,
        playerNames: <String>[playerName],
      ),
      ownerId: widget.ownerId,
      canCompete: canCompete,
      fixedQuestions: questions,
      // D-15.3: streak and streak warning after every game.
      onSaved: (_) =>
          unawaited(reminders?.onMatchFinished(uid: uid, isGuest: !canCompete)),
    );
    unawaited(game.load());
    _voice?.dispose();
    _game?.dispose();
    _game = game;
    _voice = QuestionVoice(
      tts: context.read<TtsService>(),
      speech: context.read<SpeechService>(),
      game: game,
      autoRead: widget.autoRead,
    );
    _setState(_DailyState.ready);
  }

  void _fail(String message) {
    _error = message;
    _setState(_DailyState.error);
  }

  void _setState(_DailyState state) {
    if (!mounted) return;
    setState(() => _state = state);
  }

  @override
  void dispose() {
    _voice?.dispose();
    _game?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _DailyState.loading:
        return const Scaffold(
          body: LoadingStateWidget(
            key: Key('daily-challenge-loading'),
            message: 'Loading daily challenge...',
          ),
        );
      case _DailyState.played:
        return _MessageView(
          key: const Key('daily-challenge-played'),
          icon: Icons.event_available_outlined,
          title: dailyPlayedTitle,
          message: dailyPlayedMessage,
          actionLabel: 'Back to Home',
          onAction: () => context.go(RouteNames.home),
        );
      case _DailyState.error:
        return _MessageView(
          key: const Key('daily-challenge-error'),
          icon: Icons.cloud_off_outlined,
          title: "Today's challenge could not load",
          message: _error ?? '',
          actionLabel: 'Try again',
          onAction: () => unawaited(_load()),
        );
      case _DailyState.ready:
        return MultiProvider(
          providers: <SingleChildWidget>[
            ChangeNotifierProvider<GameViewModel>.value(value: _game!),
            ChangeNotifierProvider<QuestionVoice>.value(value: _voice!),
          ],
          child: QuestionScreen(
            onToggleTheme: widget.onToggleTheme,
            voice: _voice,
          ),
        );
    }
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Daily challenge')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 56, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onAction, child: Text(actionLabel)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
