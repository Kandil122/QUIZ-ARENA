import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_extensions.dart';
import 'package:quiz_arena/features/question/question_view_model.dart';
import 'package:quiz_arena/features/question/widgets/answer_option_tile.dart';
import 'package:quiz_arena/features/question/widgets/question_status_bar.dart';

const Size _phone = Size(400, 800);

void _setSize(WidgetTester tester) {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, ThemeData theme, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

Color _tileFill(WidgetTester tester) {
  final material = tester.widget<Material>(
    find.descendant(
      of: find.byType(AnswerOptionTile),
      matching: find.byType(Material),
    ),
  );
  return material.color!;
}

Color _tileBorder(WidgetTester tester) {
  final material = tester.widget<Material>(
    find.descendant(
      of: find.byType(AnswerOptionTile),
      matching: find.byType(Material),
    ),
  );
  return (material.shape! as RoundedRectangleBorder).side.color;
}

Widget _tile(OptionStatus status) => AnswerOptionTile(
  letter: 'A',
  text: 'Answer',
  status: status,
  onTap: () {},
);

void main() {
  final themes = <String, ThemeData>{
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  };

  for (final entry in themes.entries) {
    final quiz = entry.value.extension<QuizColors>()!;

    group('${entry.key} theme', () {
      testWidgets('a correct answer uses the correct colours', (
        tester,
      ) async {
        _setSize(tester);

        await _pump(tester, entry.value, _tile(OptionStatus.correct));

        expect(_tileFill(tester), quiz.correctSurface);
        expect(_tileBorder(tester), quiz.correct);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
      });

      testWidgets('a wrong answer uses the wrong colours', (tester) async {
        _setSize(tester);

        await _pump(tester, entry.value, _tile(OptionStatus.wrong));

        expect(_tileFill(tester), quiz.wrongSurface);
        expect(_tileBorder(tester), quiz.wrong);
        expect(find.byIcon(Icons.cancel), findsOneWidget);
      });

      testWidgets('an unanswered option has no result colours', (
        tester,
      ) async {
        _setSize(tester);

        await _pump(tester, entry.value, _tile(OptionStatus.idle));

        expect(_tileFill(tester), isNot(quiz.correctSurface));
        expect(_tileFill(tester), isNot(quiz.wrongSurface));
        expect(find.byIcon(Icons.check_circle), findsNothing);
        expect(find.byIcon(Icons.cancel), findsNothing);
      });

      testWidgets('the timer is normal with plenty of time left', (
        tester,
      ) async {
        _setSize(tester);

        await _pump(
          tester,
          entry.value,
          const CountdownBar(secondsLeft: 14, totalSeconds: 20),
        );

        final text = tester.widget<Text>(find.text('14 s'));
        expect(text.style?.color, entry.value.colorScheme.primary);
      });

      testWidgets('the timer turns to the warning colour at 5 s', (
        tester,
      ) async {
        _setSize(tester);

        await _pump(
          tester,
          entry.value,
          const CountdownBar(secondsLeft: 5, totalSeconds: 20),
        );

        final text = tester.widget<Text>(find.text('5 s'));
        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(text.style?.color, quiz.timerWarning);
        expect(bar.color, quiz.timerWarning);
        expect(bar.backgroundColor, quiz.timerWarningSurface);
      });
    });
  }
}
