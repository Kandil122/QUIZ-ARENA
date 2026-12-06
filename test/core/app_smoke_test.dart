import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/app.dart';

void main() {
  testWidgets('app starts and shows the Quiz Arena title', (tester) async {
    await tester.pumpWidget(const QuizArenaApp());

    expect(find.text('Quiz Arena'), findsOneWidget);
  });
}
