import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/responsive/breakpoints.dart';
import 'package:quiz_arena/core/responsive/responsive_layout.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';

void main() {
  testWidgets('wide layout starts at 600 dp and includes landscape', (
    tester,
  ) async {
    Future<void> pumpWithSize(Size size) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(size: size),
            child: Builder(
              builder: (context) =>
                  Text(isWideLayout(context) ? 'wide' : 'phone'),
            ),
          ),
        ),
      );
    }

    await pumpWithSize(const Size(599, 800));
    expect(find.text('phone'), findsOneWidget);

    await pumpWithSize(const Size(600, 800));
    expect(find.text('wide'), findsOneWidget);

    await pumpWithSize(const Size(599, 400));
    expect(find.text('wide'), findsOneWidget);
  });

  testWidgets('switching layouts preserves each subtree state', (tester) async {
    Widget buildApp(Size size) {
      return MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: const Scaffold(
            body: ResponsiveLayout(
              phone: _Counter(label: 'phone'),
              wide: _Counter(label: 'wide'),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildApp(const Size(400, 800)));
    await tester.tap(find.text('phone: 0'));
    await tester.pump();
    expect(find.text('phone: 1'), findsOneWidget);

    await tester.pumpWidget(buildApp(const Size(800, 600)));
    expect(find.text('wide: 0'), findsOneWidget);

    await tester.pumpWidget(buildApp(const Size(400, 800)));
    expect(find.text('phone: 1'), findsOneWidget);
  });
}

class _Counter extends StatefulWidget {
  const _Counter({required this.label});

  final String label;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => setState(() => _count++),
        child: Text('${widget.label}: $_count'),
      ),
    );
  }
}
