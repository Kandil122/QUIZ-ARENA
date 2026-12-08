import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_extensions.dart';
import '../profile_view_model.dart';

/// Avatar, nickname, total points and streak at the top of the profile.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({required this.viewModel, super.key});

  final ProfileViewModel viewModel;

  static final NumberFormat _number = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final profile = viewModel.profile.value;

    final name =
        profile?.nickname ??
        (viewModel.uid == null
            ? 'Not signed in'
            : viewModel.isGuest
            ? 'Guest player'
            : '');
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return Padding(
      padding: EdgeInsets.all(spacing.md),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            child: viewModel.hasAccount
                ? Text(
                    initial,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: colors.onPrimary,
                    ),
                  )
                : const Icon(Icons.person_outline),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  name,
                  key: const Key('profile-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: spacing.xs),
                if (profile != null)
                  Wrap(
                    spacing: spacing.md,
                    runSpacing: spacing.xs,
                    children: <Widget>[
                      _Fact(
                        icon: Icons.emoji_events_outlined,
                        text: '${_number.format(profile.totalPoints)} pts',
                      ),
                      _Fact(
                        icon: Icons.local_fire_department_outlined,
                        text:
                            '${profile.dailyStreak} '
                            'day${profile.dailyStreak == 1 ? '' : 's'} streak',
                      ),
                    ],
                  )
                else
                  Text(
                    viewModel.hasAccount
                        ? 'Loading profile…'
                        : 'Create an account to save your stats.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        SizedBox(width: spacing.xs),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
