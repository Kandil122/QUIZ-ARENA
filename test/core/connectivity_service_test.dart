import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/connectivity/connectivity_service.dart';
import 'package:quiz_arena/core/connectivity/offline_banner.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';

void main() {
  test('each listener receives the initial status and later changes', () async {
    final changes = StreamController<bool>.broadcast();
    addTearDown(changes.close);
    final service = ConnectivityService.withStreams(
      initialStatus: () async => true,
      statusChanges: () => changes.stream,
    );

    final first = service.onConnectivityChanged.take(2).toList();
    final second = service.onConnectivityChanged.take(2).toList();
    await Future<void>.delayed(Duration.zero);
    changes.add(false);

    expect(await first, <bool>[true, false]);
    expect(await second, <bool>[true, false]);
  });

  testWidgets(
    'offline banner appears and disappears after connectivity changes',
    (tester) async {
      final changes = StreamController<bool>.broadcast();
      addTearDown(changes.close);
      final service = ConnectivityService.withStreams(
        initialStatus: () async => true,
        statusChanges: () => changes.stream,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: OfflineBanner(connectivityService: service)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('You are offline. Scores will sync when you reconnect.'),
        findsNothing,
      );

      changes.add(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.text('You are offline. Scores will sync when you reconnect.'),
        findsOneWidget,
      );

      changes.add(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.text('You are offline. Scores will sync when you reconnect.'),
        findsNothing,
      );
    },
  );
}
