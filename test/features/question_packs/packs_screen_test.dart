import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/features/question_packs/pack_actions.dart';
import 'package:quiz_arena/features/question_packs/pack_detail_screen.dart';
import 'package:quiz_arena/features/question_packs/packs_screen.dart';
import 'package:quiz_arena/features/question_packs/packs_view_model.dart';

const Size _phone = Size(400, 800);
const Size _tablet = Size(1200, 800);

class _Calls {
  final List<String> played = <String>[];
  final List<String> edited = <String>[];
  final List<String> opened = <String>[];
  int created = 0;
  int imported = 0;

  PackNavigation get navigation => PackNavigation(
    onPlay: (QuestionPack pack) => played.add(pack.id),
    onEdit: (QuestionPack pack) => edited.add(pack.id),
    onCreate: () => created++,
    onOpenDetail: (QuestionPack pack) => opened.add(pack.id),
    onImport: () => imported++,
  );
}

Future<PacksViewModel> _pumpPacks(
  WidgetTester tester, {
  required Size size,
  required _Calls calls,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final viewModel = PacksViewModel(
    repository: FakePackRepository(random: Random(5)),
  );
  await viewModel.load();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: ChangeNotifierProvider<PacksViewModel>.value(
        value: viewModel,
        child: PacksScreen(navigation: calls.navigation),
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(viewModel.dispose);
  return viewModel;
}

void main() {
  group('phone layout', () {
    testWidgets('lists own and imported packs and opens a pack', (
      tester,
    ) async {
      final calls = _Calls();
      await _pumpPacks(tester, size: _phone, calls: calls);

      expect(find.text('Question packs'), findsOneWidget);
      expect(find.text('Quick Maths'), findsOneWidget);
      expect(find.text('World Capitals'), findsOneWidget);
      expect(find.text('6 questions · Imported'), findsOneWidget);
      expect(find.text('Play'), findsNothing, reason: 'no detail pane');

      await tester.tap(find.text('Quick Maths'));
      expect(calls.opened, ['fake-pack-1']);

      await tester.tap(find.text('New pack'));
      expect(calls.created, 1);

      await tester.tap(find.byTooltip('Import a pack by code'));
      expect(calls.imported, 1);
    });

    testWidgets('filter shows only imported packs', (tester) async {
      await _pumpPacks(tester, size: _phone, calls: _Calls());

      await tester.tap(find.text('Imported'));
      await tester.pumpAndSettle();

      expect(find.text('World Capitals'), findsOneWidget);
      expect(find.text('Quick Maths'), findsNothing);
    });

    testWidgets('menu deletes a pack after confirming', (tester) async {
      final viewModel = await _pumpPacks(tester, size: _phone, calls: _Calls());

      await tester.tap(find.byTooltip('Pack actions').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete pack?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Quick Maths'), findsNothing);
      expect(viewModel.allPacks, hasLength(1));
    });

    testWidgets('dark theme renders the list', (tester) async {
      await _pumpPacks(
        tester,
        size: _phone,
        calls: _Calls(),
        theme: AppTheme.dark(),
      );

      final context = tester.element(find.byType(PacksScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(find.text('Quick Maths'), findsOneWidget);
    });
  });

  group('wide layout', () {
    testWidgets('shows the list and the selected pack side by side', (
      tester,
    ) async {
      final calls = _Calls();
      await _pumpPacks(tester, size: _tablet, calls: calls);

      expect(find.text('World Capitals'), findsNWidgets(2));
      expect(find.text('What is the capital of Japan?'), findsOneWidget);
      expect(find.text('Osaka'), findsNothing, reason: 'answers stay hidden');

      await tester.tap(find.text('Quick Maths'));
      await tester.pumpAndSettle();

      expect(calls.opened, isEmpty, reason: 'wide selects instead');
      expect(find.text('What is 7 x 8?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Play'));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Edit'));
      expect(calls.played, ['fake-pack-1']);
      expect(calls.edited, ['fake-pack-1']);
    });

    testWidgets('imported packs cannot be edited', (tester) async {
      await _pumpPacks(tester, size: _tablet, calls: _Calls());

      final edit = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Edit'),
      );
      expect(edit.onPressed, isNull);
    });

    testWidgets('share shows the new code', (tester) async {
      final viewModel = await _pumpPacks(
        tester,
        size: _tablet,
        calls: _Calls(),
        theme: AppTheme.dark(),
      );

      await tester.tap(find.text('Quick Maths'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Share'));
      await tester.pumpAndSettle();

      final code = viewModel.packById('fake-pack-1')!.shareCode!;
      expect(find.text('Pack shared'), findsOneWidget);
      expect(find.text(code), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Code $code'), findsOneWidget);
    });
  });

  group('pack detail screen', () {
    Future<void> pumpDetail(
      WidgetTester tester,
      String packId,
      VoidCallback onDeleted,
    ) async {
      tester.view.physicalSize = _phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final viewModel = PacksViewModel(repository: FakePackRepository());
      addTearDown(viewModel.dispose);
      await viewModel.load(selectId: packId);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ChangeNotifierProvider<PacksViewModel>.value(
            value: viewModel,
            child: PackDetailScreen(
              packId: packId,
              navigation: _Calls().navigation,
              onDeleted: onDeleted,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the pack and reports a delete', (tester) async {
      var deleted = false;
      await pumpDetail(tester, 'fake-pack-1', () => deleted = true);

      expect(find.text('Quick Maths'), findsNWidgets(2), reason: 'bar + pane');
      expect(find.text('5 questions'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(deleted, isTrue);
    });

    testWidgets('unknown pack shows a not-found message', (tester) async {
      await pumpDetail(tester, 'missing', () {});

      expect(
        find.text('This pack was not found. It may have been deleted.'),
        findsOneWidget,
      );
    });
  });
}
