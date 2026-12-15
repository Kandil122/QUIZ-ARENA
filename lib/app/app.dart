import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config/env_config.dart';
import '../core/errors/app_exception.dart';
import '../core/settings/settings_repository.dart';
import '../core/theme/app_theme.dart';
import '../features/settings/settings_view_model.dart';
import '../services/notifications/notification_host.dart';
import 'di/providers.dart';
import 'router/app_router.dart';

/// Root widget of Quiz Arena. Owner: Member A.
///
class QuizArenaApp extends StatelessWidget {
  const QuizArenaApp({
    required this.settingsRepository,
    super.key,
    this.dependencyConfig = const AppDependencyConfig.allFakes(),
    this.envConfig = EnvConfig.development,
  });

  final SettingsRepository settingsRepository;
  final AppDependencyConfig dependencyConfig;
  final EnvConfig envConfig;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: buildAppProviders(dependencyConfig, envConfig: envConfig),
      child: _ThemedRouterApp(settingsRepository: settingsRepository),
    );
  }
}

class _ThemedRouterApp extends StatefulWidget {
  const _ThemedRouterApp({required this.settingsRepository});

  final SettingsRepository settingsRepository;

  @override
  State<_ThemedRouterApp> createState() => _ThemedRouterAppState();
}

class _ThemedRouterAppState extends State<_ThemedRouterApp> {
  late final SettingsViewModel _settingsViewModel = SettingsViewModel(
    repository: widget.settingsRepository,
  );
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  late final router = createAppRouter(
    onToggleTheme: _toggleTheme,
    settingsViewModel: _settingsViewModel,
  );

  void _toggleTheme(Brightness currentBrightness) {
    unawaited(
      _saveThemeMode(
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
      ),
    );
  }

  Future<void> _saveThemeMode(ThemeMode themeMode) async {
    try {
      await _settingsViewModel.setThemeMode(themeMode);
    } on Storage {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Could not save the theme setting.')),
      );
    }
  }

  @override
  void dispose() {
    router.dispose();
    _settingsViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settingsViewModel,
      // D-15: notification setup, permission and deep links.
      builder: (context, _) => NotificationHost(
        router: router,
        settings: _settingsViewModel,
        child: MaterialApp.router(
          title: 'Quiz Arena',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _scaffoldMessengerKey,
          themeMode: _settingsViewModel.settings.themeMode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          routerConfig: router,
        ),
      ),
    );
  }
}
