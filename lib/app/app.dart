import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_extensions.dart';

/// Root widget of Quiz Arena. Owner: Member A.
///
class QuizArenaApp extends StatelessWidget {
  const QuizArenaApp({super.key, this.themeMode = ThemeMode.system});

  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const _BootstrapPlaceholder(),
    );
  }
}

class _BootstrapPlaceholder extends StatelessWidget {
  const _BootstrapPlaceholder();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Quiz Arena', style: textTheme.displaySmall),
            SizedBox(height: Theme.of(context).extension<AppSpacing>()!.sm),
            Text('Project bootstrap ready', style: textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
