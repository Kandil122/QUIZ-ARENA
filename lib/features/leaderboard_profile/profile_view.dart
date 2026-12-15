import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/match.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/question_cache_dao.dart';
import '../../services/voice/command_parser.dart';
import '../game_shared/voice_mic_button.dart';
import 'profile_view_model.dart';
import 'widgets/profile_challenges_tab.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_history_tab.dart';
import 'widgets/profile_settings_tab.dart';
import 'widgets/profile_stats_tab.dart';

/// Stats, match history, challenges and settings. Owner: Member D.
///
/// Phones show the four sections as tabs under the header. Tablets and
/// landscape show the header and a section list on the left, with the
/// open section on the right.
class ProfileView extends StatefulWidget {
  const ProfileView({
    this.viewModel,
    this.uid,
    this.initialTab = ProfileTab.stats,
    this.settings,
    this.onOpenMatch,
    this.onOpenChallenge,
    this.onSignOut,
    this.onCreateAccount,
    super.key,
  });

  /// Pass one in for tests. When null, the screen builds its own from the
  /// repository providers, for [uid] or else the signed-in player.
  final ProfileViewModel? viewModel;
  final String? uid;
  final ProfileTab initialTab;

  /// A's `SettingsTab` (A-06), passed in by the route. Without it the
  /// settings tab shows a disabled placeholder (used in tests).
  final Widget? settings;
  final ValueChanged<Match>? onOpenMatch;
  final ValueChanged<Challenge>? onOpenChallenge;
  final VoidCallback? onSignOut;
  final VoidCallback? onCreateAccount;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView>
    with SingleTickerProviderStateMixin {
  late final ProfileViewModel _viewModel =
      widget.viewModel ?? _createViewModel();

  /// Shared by both layouts, so the open section survives rotation.
  late final TabController _tabs = TabController(
    length: ProfileTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  )..addListener(_onTabChanged);
  ChallengeBox _challengeBox = ChallengeBox.received;

  ProfileViewModel _createViewModel() {
    final user = context.read<AuthRepository>().currentUser;
    final uid = widget.uid ?? user?.uid;
    return ProfileViewModel(
      uid: uid,
      isGuest: widget.uid == null && (user?.isGuest ?? false),
      profiles: context.read<ProfileRepository>(),
      matches: context.read<MatchRepository>(),
      challenges: context.read<ChallengeRepository>(),
      categories: context.read<QuestionCacheDao>(),
    );
  }

  void _onTabChanged() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTabChanged)
      ..dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  Widget _section(ProfileTab tab) => switch (tab) {
    ProfileTab.stats => ProfileStatsTab(viewModel: _viewModel),
    ProfileTab.history => ProfileHistoryTab(
      viewModel: _viewModel,
      onOpenMatch: widget.onOpenMatch,
    ),
    ProfileTab.challenges => ProfileChallengesTab(
      viewModel: _viewModel,
      box: _challengeBox,
      onBoxChanged: (box) => setState(() => _challengeBox = box),
      onOpenChallenge: widget.onOpenChallenge,
    ),
    ProfileTab.settings => ProfileSettingsTab(
      viewModel: _viewModel,
      settings: widget.settings,
      onSignOut: widget.onSignOut,
      onCreateAccount: widget.onCreateAccount,
    ),
  };

  /// B-15: "history" and "my challenges" open those two tabs.
  List<VoiceCommand> _voiceCommands() => <VoiceCommand>[
    VoiceCommand(
      phrases: const <String>['stats', 'statistics'],
      action: () => _tabs.animateTo(ProfileTab.stats.index),
    ),
    VoiceCommand(
      phrases: const <String>['history', 'match history'],
      action: () => _tabs.animateTo(ProfileTab.history.index),
    ),
    VoiceCommand(
      phrases: const <String>['my challenges', 'challenges'],
      action: () => _tabs.animateTo(ProfileTab.challenges.index),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => wide ? _buildWide(context) : _buildPhone(),
    );
  }

  Widget _buildPhone() {
    return Scaffold(
      key: const Key('profile-phone'),
      appBar: AppBar(
        title: const Text('Profile'),
        actions: <Widget>[VoiceMicButton(commands: _voiceCommands())],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ProfileHeader(viewModel: _viewModel),
            TabBar(
              controller: _tabs,
              tabs: <Widget>[
                for (final tab in ProfileTab.values)
                  Tab(
                    key: Key('profile-tab-${tab.name}'),
                    icon: Icon(_icon(tab)),
                    text: _label(tab),
                  ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: <Widget>[
                  for (final tab in ProfileTab.values) _section(tab),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWide(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final selected = ProfileTab.values[_tabs.index];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: <Widget>[VoiceMicButton(commands: _voiceCommands())],
      ),
      body: SafeArea(
        top: false,
        child: Row(
          key: const Key('profile-wide'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: 300,
              child: ListView(
                padding: EdgeInsets.only(bottom: spacing.md),
                children: <Widget>[
                  ProfileHeader(viewModel: _viewModel),
                  const Divider(height: 1),
                  SizedBox(height: spacing.sm),
                  for (final tab in ProfileTab.values)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xs / 2,
                      ),
                      child: ListTile(
                        key: Key('profile-nav-${tab.name}'),
                        selected: tab == selected,
                        selectedTileColor: theme.colorScheme.secondaryContainer,
                        selectedColor: theme.colorScheme.onSecondaryContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radii.xl),
                        ),
                        leading: Icon(_icon(tab)),
                        title: Text(_label(tab)),
                        onTap: () => setState(() => _tabs.index = tab.index),
                      ),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey<ProfileTab>(selected),
                child: _section(selected),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _label(ProfileTab tab) => switch (tab) {
    ProfileTab.stats => 'Stats',
    ProfileTab.history => 'History',
    ProfileTab.challenges => 'Challenges',
    ProfileTab.settings => 'Settings',
  };

  static IconData _icon(ProfileTab tab) => switch (tab) {
    ProfileTab.stats => Icons.insights_outlined,
    ProfileTab.history => Icons.history,
    ProfileTab.challenges => Icons.sports_kabaddi_outlined,
    ProfileTab.settings => Icons.settings_outlined,
  };
}
