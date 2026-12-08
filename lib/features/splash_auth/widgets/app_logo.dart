import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';

/// The Quiz Arena logo mark: a rounded gradient square with a quiz icon.
/// Colours come from the theme, so it works in light and dark mode.
class AppLogo extends StatelessWidget {
  const AppLogo({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radii = Theme.of(context).extension<AppRadii>()!;
    final radius = size >= 96 ? radii.xl : radii.lg;

    return Semantics(
      label: 'Quiz Arena logo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[colors.primary, colors.tertiary],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.35),
                blurRadius: size / 5,
                offset: Offset(0, size / 16),
              ),
            ],
          ),
          child: ExcludeSemantics(
            child: Icon(
              Icons.quiz_rounded,
              size: size * 0.56,
              color: colors.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
