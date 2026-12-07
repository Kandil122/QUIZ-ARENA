import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_extensions.dart';

void main() {
  testWidgets('app starts and shows the Quiz Arena title', (tester) async {
    await tester.pumpWidget(const QuizArenaApp());

    expect(find.text('Quiz Arena'), findsOneWidget);
  });

  testWidgets('app switches between light and dark themes', (tester) async {
    await tester.pumpWidget(
      QuizArenaApp(key: UniqueKey(), themeMode: ThemeMode.light),
    );

    final lightContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(lightContext).brightness, Brightness.light);

    await tester.pumpWidget(
      QuizArenaApp(key: UniqueKey(), themeMode: ThemeMode.dark),
    );

    final darkContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(darkContext).brightness, Brightness.dark);
  });

  test('theme exposes spacing, radii and quiz-colour extensions', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.extension<AppSpacing>()?.md, 16);
    expect(light.extension<AppRadii>()?.xl, 28);
    expect(light.extension<QuizColors>()?.correct, const Color(0xFF2E7D32));
    expect(dark.extension<QuizColors>()?.correct, const Color(0xFFA5D6A7));
  });

  test('light and dark themes use readable primary text', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.colorScheme.onSurface, const Color(0xFF1E293B));
    expect(dark.colorScheme.onSurface, const Color(0xFFF8FAFC));
  });
}
