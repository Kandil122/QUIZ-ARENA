import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/features/question_packs/import_pack_screen.dart';
import 'package:quiz_arena/features/question_packs/import_pack_view_model.dart';

const Size _phone = Size(400, 800);
const Size _wide = Size(1200, 800);

void main() {
  group('ImportPackViewModel', () {
    late FakePackRepository repository;
    late ImportPackViewModel viewModel;

    setUp(() {
      repository = FakePackRepository();
      viewModel = ImportPackViewModel(repository: repository);
    });

    tearDown(() => viewModel.dispose());

    test('needs a complete code before importing', () {
      viewModel.code.text = 'QZ7';
      expect(viewModel.canImport, isFalse);
      viewModel.code.text = 'qz7k2m';
      expect(viewModel.normalisedCode, fakeSharedPackCode);
      expect(viewModel.canImport, isTrue);
    });

    test('imports the pack and saves it locally', () async {
      viewModel.code.text = fakeSharedPackCode;
      await viewModel.importPack();

      expect(viewModel.status, ImportPackStatus.imported);
      final pack = viewModel.imported!;
      expect(pack.isImported, isTrue);
      expect(await repository.get(pack.id), pack);
    });

    test('an unknown code shows an error until the code changes', () async {
      viewModel.code.text = 'ABCDEF';
      await viewModel.importPack();

      expect(viewModel.status, ImportPackStatus.error);
      expect(viewModel.errorMessage, 'No pack with that code.');

      viewModel.code.text = 'ABCDEG';
      expect(viewModel.status, ImportPackStatus.idle);
      expect(viewModel.errorMessage, isNull);
    });

    test('reset clears the code and the result', () async {
      viewModel.code.text = fakeSharedPackCode;
      await viewModel.importPack();
      viewModel.reset();

      expect(viewModel.code.text, isEmpty);
      expect(viewModel.imported, isNull);
      expect(viewModel.status, ImportPackStatus.idle);
    });
  });

  group('ImportPackScreen', () {
    Future<ImportPackViewModel> pump(
      WidgetTester tester, {
      required Size size,
      ThemeData? theme,
      List<QuestionPack>? opened,
      List<QuestionPack>? played,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final viewModel = ImportPackViewModel(repository: FakePackRepository());
      addTearDown(viewModel.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme ?? AppTheme.light(),
          home: ChangeNotifierProvider<ImportPackViewModel>.value(
            value: viewModel,
            child: ImportPackScreen(
              onOpenPack: (pack) => opened?.add(pack),
              onPlayPack: (pack) => played?.add(pack),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return viewModel;
    }

    Finder codeField() => find.byKey(const ValueKey<String>('import-code'));

    testWidgets('phone: imports by code and offers to play', (tester) async {
      final opened = <QuestionPack>[];
      final played = <QuestionPack>[];
      final viewModel = await pump(
        tester,
        size: _phone,
        opened: opened,
        played: played,
      );

      expect(find.text('How it works'), findsOneWidget);
      final importButton = find.widgetWithText(FilledButton, 'Import');
      expect(tester.widget<FilledButton>(importButton).onPressed, isNull);

      await tester.enterText(codeField(), 'qz7k2m');
      await tester.pump();
      expect(viewModel.code.text, fakeSharedPackCode, reason: 'upper case');

      await tester.tap(importButton);
      await tester.pumpAndSettle();

      expect(find.text('Pack imported'), findsOneWidget);
      expect(find.text('Nature Basics'), findsOneWidget);
      expect(find.text('How it works'), findsNothing);

      await tester.ensureVisible(find.text('View pack'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play now'));
      await tester.tap(find.text('View pack'));
      expect(played.single.title, 'Nature Basics');
      expect(opened.single.title, 'Nature Basics');
    });

    testWidgets('wide: shows the error for an unknown code (dark theme)', (
      tester,
    ) async {
      await pump(tester, size: _wide, theme: AppTheme.dark());

      final context = tester.element(find.byType(ImportPackScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(find.text('How it works'), findsOneWidget);

      await tester.enterText(codeField(), 'ABCDEF');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('No pack with that code.'), findsOneWidget);
    });

    testWidgets('the code survives rotation', (tester) async {
      final viewModel = await pump(tester, size: _phone);
      await tester.enterText(codeField(), 'QZ7K');

      tester.view.physicalSize = _wide;
      await tester.pumpAndSettle();
      expect(viewModel.code.text, 'QZ7K');
      final field = tester.widget<TextField>(codeField());
      expect(field.controller!.text, 'QZ7K');
    });
  });
}
