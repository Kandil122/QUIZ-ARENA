import 'package:flutter/material.dart';

import '../../core/theme/theme_extensions.dart';

/// Short access to the theme extensions, so widgets never hard-code
/// spacing, radii or quiz colours.
extension GameThemeContext on BuildContext {
  AppSpacing get spacing => Theme.of(this).extension<AppSpacing>()!;

  AppRadii get radii => Theme.of(this).extension<AppRadii>()!;

  QuizColors get quizColors => Theme.of(this).extension<QuizColors>()!;
}
