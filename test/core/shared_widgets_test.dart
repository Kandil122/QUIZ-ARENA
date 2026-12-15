import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/widgets/empty_state_widget.dart';
import 'package:quiz_arena/core/widgets/error_state_widget.dart';
import 'package:quiz_arena/core/widgets/loading_state_widget.dart';
import 'package:quiz_arena/core/widgets/primary_button.dart';

Widget _themedApp(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('loading state shows progress and its message', (tester) async {
    await tester.pumpWidget(
      _themedApp(const LoadingStateWidget(message: 'Loading questions')),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading questions'), findsOneWidget);
  });

  testWidgets('error state invokes retry', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      _themedApp(
        ErrorStateWidget(
          message: 'Could not load questions',
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(find.text('Could not load questions'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  testWidgets('empty state shows its message', (tester) async {
    await tester.pumpWidget(
      _themedApp(const EmptyStateWidget(message: 'No questions found')),
    );

    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.text('No questions found'), findsOneWidget);
  });

  for (final theme in <String, ThemeData>{
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    testWidgets('shared states render in ${theme.key} theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme.value,
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                Expanded(child: LoadingStateWidget(message: 'Loading')),
                Expanded(child: EmptyStateWidget(message: 'Nothing here')),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Loading'), findsOneWidget);
      expect(find.text('Nothing here'), findsOneWidget);
    });
  }

  testWidgets('primary button invokes its callback', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      _themedApp(
        PrimaryButton(label: 'Start quiz', onPressed: () => pressed = true),
      ),
    );

    await tester.tap(find.text('Start quiz'));
    expect(pressed, isTrue);
  });
}
