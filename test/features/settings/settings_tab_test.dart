import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/settings/settings_tab.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';

void main() {
  testWidgets('theme selection changes the app theme immediately', (
    tester,
  ) async {
    final viewModel = SettingsViewModel(
      repository: InMemorySettingsRepository(
        initialSettings: const AppSettings(themeMode: ThemeMode.light),
      ),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_settingsApp(viewModel));
    expect(
      Theme.of(tester.element(find.text('Appearance'))).brightness,
      Brightness.light,
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(viewModel.settings.themeMode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Appearance'))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(viewModel.settings.themeMode, ThemeMode.system);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(viewModel.settings.themeMode, ThemeMode.light);
  });

  testWidgets('voice switch updates the view-model immediately', (
    tester,
  ) async {
    final viewModel = SettingsViewModel(
      repository: InMemorySettingsRepository(),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_settingsApp(viewModel));
    await tester.tap(find.text('Voice questions'));
    await tester.pumpAndSettle();

    expect(viewModel.settings.voiceEnabled, isTrue);
  });

  testWidgets('shows reminder time using local time formatting', (
    tester,
  ) async {
    final viewModel = SettingsViewModel(
      repository: InMemorySettingsRepository(
        initialSettings: const AppSettings(
          reminderTime: TimeOfDay(hour: 20, minute: 35),
        ),
      ),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_settingsApp(viewModel));

    expect(find.text('Daily reminder'), findsOneWidget);
    expect(find.text('8:35 PM'), findsOneWidget);

    await viewModel.setReminderTime(const TimeOfDay(hour: 7, minute: 15));
    await tester.pumpAndSettle();

    expect(find.text('7:15 AM'), findsOneWidget);
  });
}

Widget _settingsApp(SettingsViewModel viewModel) {
  return ChangeNotifierProvider<SettingsViewModel>.value(
    value: viewModel,
    child: AnimatedBuilder(
      animation: viewModel,
      builder: (context, _) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: viewModel.settings.themeMode,
        home: const Scaffold(body: SettingsTab()),
      ),
    ),
  );
}
