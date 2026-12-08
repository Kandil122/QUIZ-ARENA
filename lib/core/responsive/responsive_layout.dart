import 'package:flutter/material.dart';

import 'breakpoints.dart';

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({required this.phone, required this.wide, super.key});

  final Widget phone;
  final Widget wide;

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: isWideLayout(context) ? 1 : 0,
      children: <Widget>[phone, wide],
    );
  }
}
