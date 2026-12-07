import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router/route_names.dart';
import '../../domain/models/game_config.dart';
import '../game_shared/game_responsive.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/theme_toggle_button.dart';
import 'game_setup_view_model.dart';
import 'widgets/setup_sections.dart';

/// Game Setup: category, difficulty, number of questions, and the player
/// names for pass-and-play. Phone: one column. Wide: two columns.
class GameSetupScreen extends StatelessWidget {
  const GameSetupScreen({this.onToggleTheme, super.key});

  final ValueChanged<Brightness>? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<GameSetupViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Game setup'),
        actions: <Widget>[ThemeToggleButton(onToggleTheme: onToggleTheme)],
      ),
      body: SafeArea(child: _buildBody(context, viewModel)),
    );
  }

  Widget _buildBody(BuildContext context, GameSetupViewModel viewModel) {
    switch (viewModel.loadState) {
      case SetupLoadState.loading:
        return const Center(child: CircularProgressIndicator());
      case SetupLoadState.error:
        return _SetupError(
          message: viewModel.errorMessage ?? 'Something went wrong.',
          onRetry: viewModel.loadCategories,
        );
      case SetupLoadState.ready:
        return GameResponsiveLayout(
          phone: _PhoneLayout(viewModel: viewModel, onStart: _start),
          wide: _WideLayout(viewModel: viewModel, onStart: _start),
        );
    }
  }

  void _start(BuildContext context, GameConfig config) {
    context.push(RouteNames.question, extra: config);
  }
}

class _PhoneLayout extends StatelessWidget {
  const _PhoneLayout({required this.viewModel, required this.onStart});

  final GameSetupViewModel viewModel;
  final void Function(BuildContext context, GameConfig config) onStart;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return ListView(
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        CategoryPicker(viewModel: viewModel),
        SizedBox(height: spacing.lg),
        DifficultyPicker(viewModel: viewModel),
        SizedBox(height: spacing.lg),
        AmountPicker(viewModel: viewModel),
        SizedBox(height: spacing.md),
        PlayersPicker(viewModel: viewModel),
        SizedBox(height: spacing.lg),
        StartGameButton(
          viewModel: viewModel,
          onStart: (config) => onStart(context, config),
        ),
      ],
    );
  }
}

class _WideLayout extends StatelessWidget {
  const _WideLayout({required this.viewModel, required this.onStart});

  final GameSetupViewModel viewModel;
  final void Function(BuildContext context, GameConfig config) onStart;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.lg),
            children: <Widget>[
              CategoryPicker(viewModel: viewModel),
              SizedBox(height: spacing.lg),
              DifficultyPicker(viewModel: viewModel),
              SizedBox(height: spacing.lg),
              AmountPicker(viewModel: viewModel),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.lg),
            children: <Widget>[
              PlayersPicker(viewModel: viewModel),
              SizedBox(height: spacing.lg),
              StartGameButton(
                viewModel: viewModel,
                onStart: (config) => onStart(context, config),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SetupError extends StatelessWidget {
  const _SetupError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              message,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.md),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
