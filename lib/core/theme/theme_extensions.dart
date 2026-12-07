import 'package:flutter/material.dart';

@immutable
class AppSpacing extends ThemeExtension<AppSpacing> {
  const AppSpacing({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
  });

  const AppSpacing.light() : xs = 4, sm = 8, md = 16, lg = 24, xl = 32;

  const AppSpacing.dark() : xs = 4, sm = 8, md = 16, lg = 24, xl = 32;

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;

  @override
  AppSpacing copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
  }) {
    return AppSpacing(
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
    );
  }

  @override
  AppSpacing lerp(ThemeExtension<AppSpacing>? other, double t) {
    if (other is! AppSpacing) return this;
    return AppSpacing(
      xs: lerpDouble(xs, other.xs, t),
      sm: lerpDouble(sm, other.sm, t),
      md: lerpDouble(md, other.md, t),
      lg: lerpDouble(lg, other.lg, t),
      xl: lerpDouble(xl, other.xl, t),
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

@immutable
class AppRadii extends ThemeExtension<AppRadii> {
  const AppRadii({
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
  });

  const AppRadii.light() : sm = 8, md = 12, lg = 16, xl = 28;

  const AppRadii.dark() : sm = 8, md = 12, lg = 16, xl = 28;

  final double sm;
  final double md;
  final double lg;
  final double xl;

  @override
  AppRadii copyWith({double? sm, double? md, double? lg, double? xl}) {
    return AppRadii(
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
    );
  }

  @override
  AppRadii lerp(ThemeExtension<AppRadii>? other, double t) {
    if (other is! AppRadii) return this;
    return AppRadii(
      sm: AppSpacing.lerpDouble(sm, other.sm, t),
      md: AppSpacing.lerpDouble(md, other.md, t),
      lg: AppSpacing.lerpDouble(lg, other.lg, t),
      xl: AppSpacing.lerpDouble(xl, other.xl, t),
    );
  }
}

@immutable
class QuizColors extends ThemeExtension<QuizColors> {
  const QuizColors({
    required this.correct,
    required this.correctSurface,
    required this.wrong,
    required this.wrongSurface,
    required this.timerWarning,
    required this.timerWarningSurface,
  });

  static const light = QuizColors(
    correct: Color(0xFF2E7D32),
    correctSurface: Color(0xFFEAF6EC),
    wrong: Color(0xFFC62828),
    wrongSurface: Color(0xFFFDECEC),
    timerWarning: Color(0xFF9A6700),
    timerWarningSurface: Color(0xFFFFF4D6),
  );

  static const dark = QuizColors(
    correct: Color(0xFFA5D6A7),
    correctSurface: Color(0xFF1F4031),
    wrong: Color(0xFFEF9A9A),
    wrongSurface: Color(0xFF4A2528),
    timerWarning: Color(0xFFFFD166),
    timerWarningSurface: Color(0xFF4A3A1C),
  );

  final Color correct;
  final Color correctSurface;
  final Color wrong;
  final Color wrongSurface;
  final Color timerWarning;
  final Color timerWarningSurface;

  @override
  QuizColors copyWith({
    Color? correct,
    Color? correctSurface,
    Color? wrong,
    Color? wrongSurface,
    Color? timerWarning,
    Color? timerWarningSurface,
  }) {
    return QuizColors(
      correct: correct ?? this.correct,
      correctSurface: correctSurface ?? this.correctSurface,
      wrong: wrong ?? this.wrong,
      wrongSurface: wrongSurface ?? this.wrongSurface,
      timerWarning: timerWarning ?? this.timerWarning,
      timerWarningSurface: timerWarningSurface ?? this.timerWarningSurface,
    );
  }

  @override
  QuizColors lerp(ThemeExtension<QuizColors>? other, double t) {
    if (other is! QuizColors) return this;
    return QuizColors(
      correct: Color.lerp(correct, other.correct, t)!,
      correctSurface: Color.lerp(correctSurface, other.correctSurface, t)!,
      wrong: Color.lerp(wrong, other.wrong, t)!,
      wrongSurface: Color.lerp(wrongSurface, other.wrongSurface, t)!,
      timerWarning: Color.lerp(timerWarning, other.timerWarning, t)!,
      timerWarningSurface: Color.lerp(
        timerWarningSurface,
        other.timerWarningSurface,
        t,
      )!,
    );
  }
}
