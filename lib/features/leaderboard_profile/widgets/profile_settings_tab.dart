import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../profile_view_model.dart';

/// The settings tab. The theme, voice and reminder settings are Member A's
/// widget (A-06, #6): pass it as [settings]. Until then a placeholder
/// shows where they go. The account section below is D's.
class ProfileSettingsTab extends StatelessWidget {
  const ProfileSettingsTab({
    required this.viewModel,
    this.settings,
    this.onSignOut,
    this.onCreateAccount,
    super.key,
  });

  final ProfileViewModel viewModel;
  final Widget? settings;
  final VoidCallback? onSignOut;
  final VoidCallback? onCreateAccount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;

    return ListView(
      key: const PageStorageKey<String>('profile-settings'),
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        const _SectionTitle('App settings'),
        settings ?? const _SettingsPlaceholder(),
        SizedBox(height: spacing.lg),
        const _SectionTitle('Account'),
        if (viewModel.hasAccount)
          OutlinedButton.icon(
            key: const Key('profile-sign-out'),
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          )
        else
          FilledButton.icon(
            key: const Key('profile-create-account'),
            onPressed: onCreateAccount,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Create an account'),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

/// Shows the settings A-06 will provide, disabled for now.
class _SettingsPlaceholder extends StatelessWidget {
  const _SettingsPlaceholder();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radii = theme.extension<AppRadii>()!;
    return Card(
      key: const Key('profile-settings-placeholder'),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.md),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: const Column(
        children: <Widget>[
          ListTile(
            enabled: false,
            leading: Icon(Icons.brightness_6_outlined),
            title: Text('Theme'),
            subtitle: Text('System, light or dark'),
          ),
          Divider(height: 1),
          ListTile(
            enabled: false,
            leading: Icon(Icons.record_voice_over_outlined),
            title: Text('Voice'),
            subtitle: Text('Read questions aloud'),
          ),
          Divider(height: 1),
          ListTile(
            enabled: false,
            leading: Icon(Icons.notifications_outlined),
            title: Text('Daily reminder'),
            subtitle: Text('Pick a time to play'),
          ),
        ],
      ),
    );
  }
}
