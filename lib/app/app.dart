import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import 'di/providers.dart';
import 'router/app_router.dart';

/// Root widget of Quiz Arena. Owner: Member A.
///
class QuizArenaApp extends StatelessWidget {
  const QuizArenaApp({
    super.key,
    this.themeMode = ThemeMode.system,
    this.dependencyConfig = const AppDependencyConfig.allFakes(),
  });

  final ThemeMode themeMode;
  final AppDependencyConfig dependencyConfig;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: buildAppProviders(dependencyConfig),
      child: _ThemedRouterApp(initialThemeMode: themeMode),
    );
  }
}

class _ThemedRouterApp extends StatefulWidget {
  const _ThemedRouterApp({required this.initialThemeMode});

  final ThemeMode initialThemeMode;

  @override
  State<_ThemedRouterApp> createState() => _ThemedRouterAppState();
}

class _ThemedRouterAppState extends State<_ThemedRouterApp> {
  late ThemeMode _themeMode;
  late final router = createAppRouter(onToggleTheme: _toggleTheme);

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
  }

  void _toggleTheme(Brightness currentBrightness) {
    setState(() {
      _themeMode = currentBrightness == Brightness.dark
          ? ThemeMode.light
          : ThemeMode.dark;
    });
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}
