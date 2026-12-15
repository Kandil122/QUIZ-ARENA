import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import '../../services/voice/command_parser.dart';
import '../game_shared/voice_mic_button.dart';
import 'leaderboard_view_model.dart';
import 'widgets/leaderboard_list.dart';

/// Global and weekly rankings, with the current player's row highlighted.
/// Owner: Member D.
///
/// Phones show the two boards as tabs. Tablets and landscape show them
/// side by side.
class LeaderboardView extends StatefulWidget {
  const LeaderboardView({this.viewModel, super.key});

  /// Pass one in for tests. When null, the screen builds its own from the
  /// [LeaderboardRepository] and [AuthRepository] providers.
  final LeaderboardViewModel? viewModel;

  @override
  State<LeaderboardView> createState() => _LeaderboardViewState();
}

class _LeaderboardViewState extends State<LeaderboardView> {
  late final LeaderboardViewModel _viewModel =
      widget.viewModel ?? _createViewModel();

  LeaderboardViewModel _createViewModel() {
    final user = context.read<AuthRepository>().currentUser;
    return LeaderboardViewModel(
      repository: context.read<LeaderboardRepository>(),
      currentUid: user == null || user.isGuest ? null : user.uid,
    );
  }

  @override
  void dispose() {
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    final weeklyTitle = 'This week · W${_viewModel.weekNumber}';

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final global = LeaderboardList(
          viewModel: _viewModel,
          tab: LeaderboardTab.global,
          emptyMessage: 'No players ranked yet. Be the first!',
        );
        final weekly = LeaderboardList(
          viewModel: _viewModel,
          tab: LeaderboardTab.weekly,
          emptyMessage: 'No scores this week yet. Play a game to lead!',
        );

        if (wide) {
          return Scaffold(
            appBar: AppBar(title: const Text('Leaderboards')),
            body: SafeArea(
              top: false,
              child: Row(
                key: const Key('leaderboard-wide'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _BoardPanel(
                      icon: Icons.public,
                      title: 'All time',
                      child: global,
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: _BoardPanel(
                      icon: Icons.calendar_today_outlined,
                      title: weeklyTitle,
                      child: weekly,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return DefaultTabController(
          length: LeaderboardTab.values.length,
          child: Scaffold(
            key: const Key('leaderboard-phone'),
            appBar: AppBar(
              title: const Text('Leaderboards'),
              actions: <Widget>[
                // B-15: "global" and "weekly" open the two tabs.
                Builder(
                  builder: (context) {
                    final tabs = DefaultTabController.of(context);
                    const globalTab = 0;
                    const weeklyTab = 1;
                    return VoiceMicButton(
                      commands: <VoiceCommand>[
                        VoiceCommand(
                          phrases: const <String>['global', 'all time'],
                          action: () => tabs.animateTo(globalTab),
                        ),
                        VoiceCommand(
                          phrases: const <String>['weekly', 'this week'],
                          action: () => tabs.animateTo(weeklyTab),
                        ),
                      ],
                    );
                  },
                ),
              ],
              bottom: TabBar(
                tabs: <Widget>[
                  const Tab(
                    key: Key('leaderboard-tab-global'),
                    icon: Icon(Icons.public),
                    text: 'All time',
                  ),
                  Tab(
                    key: const Key('leaderboard-tab-weekly'),
                    icon: const Icon(Icons.calendar_today_outlined),
                    text: weeklyTitle,
                  ),
                ],
              ),
            ),
            body: SafeArea(
              top: false,
              child: TabBarView(children: <Widget>[global, weekly]),
            ),
          ),
        );
      },
    );
  }
}

/// A titled column for one board in the wide layout.
class _BoardPanel extends StatelessWidget {
  const _BoardPanel({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, 0),
          child: Row(
            children: <Widget>[
              Icon(icon, color: theme.colorScheme.primary),
              SizedBox(width: spacing.sm),
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
