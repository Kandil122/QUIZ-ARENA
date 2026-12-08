import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';

/// A centred icon and message, with an optional button. Used for the empty
/// and guest states of the leaderboard and profile, which need their own icon and an
/// action. Loading and errors use A's shared `LoadingStateWidget` and
/// `ErrorStateWidget`.
class StateMessage extends StatelessWidget {
  const StateMessage({
    required this.icon,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
              SizedBox(height: spacing.md),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...<Widget>[
                SizedBox(height: spacing.md),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
