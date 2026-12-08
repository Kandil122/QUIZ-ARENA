import 'package:flutter/material.dart';

import '../theme/theme_extensions.dart';

class LoadingStateWidget extends StatelessWidget {
  const LoadingStateWidget({this.message = 'Loading...', super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const CircularProgressIndicator(),
          SizedBox(height: spacing.md),
          Text(message, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
