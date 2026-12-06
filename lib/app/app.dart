import 'package:flutter/material.dart';

/// Root widget of Quiz Arena. Owner: Member A.
///
/// Temporary shell until the theme system (A-02, #2) and the router
/// (A-03, #3) replace the placeholder home below.
class QuizArenaApp extends StatelessWidget {
  const QuizArenaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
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
            const SizedBox(height: 8),
            Text('Project bootstrap ready', style: textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
