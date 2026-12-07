import 'package:flutter/material.dart';

/// Width in dp from which a screen uses its wide layout.
const double wideBreakpoint = 600;

/// True on tablets (width >= 600 dp) and in landscape.
bool isWideLayout(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final orientation = MediaQuery.orientationOf(context);
  return width >= wideBreakpoint || orientation == Orientation.landscape;
}

/// Shows [phone] or [wide] by the team's breakpoint rule.
///
/// Temporary: Member A is building the shared ResponsiveLayout (A-04).
/// When it is merged, replace this widget with it and delete this file.
class GameResponsiveLayout extends StatelessWidget {
  const GameResponsiveLayout({
    required this.phone,
    required this.wide,
    super.key,
  });

  final Widget phone;
  final Widget wide;

  @override
  Widget build(BuildContext context) => isWideLayout(context) ? wide : phone;
}
