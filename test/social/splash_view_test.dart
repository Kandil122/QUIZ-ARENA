import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/splash_auth/splash_view.dart';
import 'package:quiz_arena/features/splash_auth/widgets/animated_logo.dart';

void main() {
  Future<void> pumpSplash(
    WidgetTester tester, {
    required Size size,
    ThemeMode themeMode = ThemeMode.light,
    bool disableAnimations = false,
    VoidCallback? onAnimationCompleted,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            disableAnimations: disableAnimations,
          ),
          child: SplashView(onAnimationCompleted: onAnimationCompleted),
        ),
      ),
    );
  }

  const phone = Size(390, 844);
  const tablet = Size(1024, 768);
  const phoneLandscape = Size(844, 390);

  testWidgets('phone portrait uses the stacked layout', (tester) async {
    await pumpSplash(tester, size: phone);

    expect(find.byKey(const Key('splash-phone')), findsOneWidget);
    expect(find.byKey(const Key('splash-wide')), findsNothing);
    expect(find.text('Quiz Arena'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('tablet and landscape use the side-by-side layout', (
    tester,
  ) async {
    await pumpSplash(tester, size: tablet);
    expect(find.byKey(const Key('splash-wide')), findsOneWidget);

    await pumpSplash(tester, size: phoneLandscape);
    expect(find.byKey(const Key('splash-wide')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo animation plays on launch and reports completion', (
    tester,
  ) async {
    var completed = 0;
    await pumpSplash(
      tester,
      size: phone,
      onAnimationCompleted: () {
        completed++;
      },
    );

    final scale = find.descendant(
      of: find.byType(AnimatedLogo),
      matching: find.byType(ScaleTransition),
    );
    expect(tester.widget<ScaleTransition>(scale).scale.value, 0);

    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<ScaleTransition>(scale).scale.value, greaterThan(0));
    expect(completed, 0);

    await tester.pump(const Duration(milliseconds: 1000));
    expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
    expect(completed, 1);
  });

  testWidgets('reduced motion shows the logo at full size straight away', (
    tester,
  ) async {
    var completed = 0;
    await pumpSplash(
      tester,
      size: phone,
      disableAnimations: true,
      onAnimationCompleted: () => completed++,
    );
    await tester.pump();

    final scale = find.descendant(
      of: find.byType(AnimatedLogo),
      matching: find.byType(ScaleTransition),
    );
    expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
    expect(completed, 1);
  });

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final size in <Size>[phone, tablet]) {
      testWidgets('renders in ${mode.name} theme at $size', (tester) async {
        await pumpSplash(tester, size: size, themeMode: mode);
        await tester.pump(const Duration(milliseconds: 1600));

        final context = tester.element(find.byType(SplashView));
        expect(
          Theme.of(context).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        expect(
          find.text('Test your knowledge. Challenge your friends.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
