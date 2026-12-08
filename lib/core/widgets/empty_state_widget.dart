import 'package:flutter/material.dart';

import '../theme/theme_extensions.dart';

class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.inbox_outlined,
            color: theme.colorScheme.onSurfaceVariant,
            size: 40,
          ),
          SizedBox(height: spacing.md),
          Text(
            message,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
