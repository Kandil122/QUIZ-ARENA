import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';

/// A centred icon and message, with an optional button. Used for the
/// loading-failed, empty and guest states of the profile tabs.
///
/// Replace with A's shared empty/error widgets once A-04 (#4) is merged.
class StateMessage extends StatelessWidget {
  const StateMessage({
    required this.icon,
    required this.message,
    this.action,
    super.key,
  });

  /// "Try again" for an error: calls [onRetry].
  factory StateMessage.error({
    required String message,
    required VoidCallback onRetry,
    Key? key,
  }) => StateMessage(
    key: key,
    icon: Icons.cloud_off_outlined,
    message: message,
    action: FilledButton.tonalIcon(
      onPressed: onRetry,
      icon: const Icon(Icons.refresh),
      label: const Text('Try again'),
    ),
  );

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

/// A centred spinner with a screen-reader label.
class LoadingState extends StatelessWidget {
  const LoadingState({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) =>
      Center(child: CircularProgressIndicator(semanticsLabel: label));
}
