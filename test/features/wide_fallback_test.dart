import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/game_shared/wide_fallback.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(
      home: WideOrFallback(wide: Text('wide'), fallback: Text('fallback')),
    ),
  );
}

void main() {
  testWidgets('a narrow width shows the fallback', (tester) async {
    await _pump(tester, const Size(400, 800));

    expect(find.text('fallback'), findsOneWidget);
    expect(find.text('wide'), findsNothing);
  });

  testWidgets('a wide width shows the wide layout', (tester) async {
    await _pump(tester, const Size(800, 400));

    expect(find.text('wide'), findsOneWidget);
    expect(find.text('fallback'), findsNothing);
  });

  testWidgets('the switch happens at the minimum width', (tester) async {
    await _pump(tester, const Size(minWideLayoutWidth - 1, 800));
    expect(find.text('fallback'), findsOneWidget);

    await _pump(tester, const Size(minWideLayoutWidth, 800));
    await tester.pump();
    expect(find.text('wide'), findsOneWidget);
  });
}
