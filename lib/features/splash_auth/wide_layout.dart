import 'package:flutter/widgets.dart';

/// Width at which the splash and auth screens switch to their side-by-side
/// layout.
const double wideLayoutBreakpoint = 600;

/// True on tablets and in landscape. Follows the A-04 (#4) rule: 600 dp or
/// wider, or landscape. Replace with A's shared helper once #4 is merged.
bool isWideLayout(BuildContext context) {
  return MediaQuery.sizeOf(context).width >= wideLayoutBreakpoint ||
      MediaQuery.orientationOf(context) == Orientation.landscape;
}
