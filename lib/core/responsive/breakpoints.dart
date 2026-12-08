import 'package:flutter/material.dart';

const double wideLayoutBreakpoint = 600;

bool isWideLayout(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= wideLayoutBreakpoint ||
      MediaQuery.orientationOf(context) == Orientation.landscape;
}
