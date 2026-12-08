import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/theme_extensions.dart';
import '../settings/settings_tab.dart';
import '../settings/settings_view_model.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.settingsViewModel,
    this.userId,
    super.key,
  });

  final SettingsViewModel settingsViewModel;
  final String? userId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SettingsViewModel>.value(
      value: settingsViewModel,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Profile'),
            bottom: const TabBar(
              tabs: <Widget>[
                Tab(text: 'Profile'),
                Tab(text: 'Settings'),
              ],
            ),
          ),
          body: TabBarView(
            children: <Widget>[
              _ProfileOverview(userId: userId),
              const SettingsTab(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileOverview extends StatelessWidget {
  const _ProfileOverview({this.userId});

  final String? userId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final tabController = DefaultTabController.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircleAvatar(
                radius: 36,
                child: Icon(
                  Icons.person_outline,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
              ),
              SizedBox(height: spacing.md),
              Text('Profile overview', style: theme.textTheme.titleLarge),
              if (userId != null) ...<Widget>[
                SizedBox(height: spacing.xs),
                Text('Player ID: $userId'),
              ],
              SizedBox(height: spacing.lg),
              OutlinedButton.icon(
                key: const ValueKey<String>('profile-settings-button'),
                onPressed: () => tabController.animateTo(1),
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Settings'),
              ),
              SizedBox(height: spacing.xs),
              Text(
                'Theme, voice and reminder preferences',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
