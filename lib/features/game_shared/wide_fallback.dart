import 'package:flutter/material.dart';

/// The narrowest width at which a wide layout (two columns) is built.
const double minWideLayoutWidth = 480;

/// Builds the [wide] layout only when there is room for two columns.
///
/// The shared `ResponsiveLayout` keeps both layouts mounted, so the wide
/// one is also laid out on a narrow phone. Below [minWideLayoutWidth] this
/// shows the [fallback] instead, so a half-width column never overflows.
class WideOrFallback extends StatelessWidget {
  const WideOrFallback({required this.wide, required this.fallback, super.key});

  final Widget wide;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= minWideLayoutWidth ? wide : fallback,
    );
  }
}
