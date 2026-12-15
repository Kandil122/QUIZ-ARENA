import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router/route_names.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/game_config.dart';
import '../../services/voice/command_parser.dart';
import '../game_shared/game_status_views.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/theme_toggle_button.dart';
import '../game_shared/voice_mic_button.dart';
import '../game_shared/wide_fallback.dart';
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
        actions: <Widget>[
          VoiceMicButton(commands: _voiceCommands(context, viewModel)),
          ThemeToggleButton(onToggleTheme: onToggleTheme),
        ],
      ),
      body: SafeArea(child: _buildBody(context, viewModel)),
    );
  }

  /// B-15: what the player can say on Game Setup: start, a difficulty or
  /// the name of a category.
  List<VoiceCommand> _voiceCommands(
    BuildContext context,
    GameSetupViewModel viewModel,
  ) {
    final commands = <VoiceCommand>[
      VoiceCommand(
        phrases: const <String>['start', 'start game'],
        action: () {
          if (viewModel.canStart) _start(context, viewModel.buildConfig());
        },
      ),
      VoiceCommand(
        phrases: const <String>['easy'],
        action: () => viewModel.selectDifficulty('easy'),
      ),
      VoiceCommand(
        phrases: const <String>['medium'],
        action: () => viewModel.selectDifficulty('medium'),
      ),
      VoiceCommand(
        phrases: const <String>['hard'],
        action: () => viewModel.selectDifficulty('hard'),
      ),
    ];
    for (final category in viewModel.categories) {
      commands.add(
        VoiceCommand(
          phrases: <String>[category.name],
          action: () => viewModel.selectCategory(category.id),
        ),
      );
    }
    return commands;
  }

  Widget _buildBody(BuildContext context, GameSetupViewModel viewModel) {
    switch (viewModel.loadState) {
      case SetupLoadState.loading:
        return const LoadingStateWidget(message: 'Loading game setup...');
      case SetupLoadState.error:
        return GameErrorView(
          message: viewModel.errorMessage ?? 'Something went wrong.',
          onRetry: viewModel.loadCategories,
        );
      case SetupLoadState.ready:
        final phone = _PhoneLayout(viewModel: viewModel, onStart: _start);
        return ResponsiveLayout(
          phone: phone,
          wide: WideOrFallback(
            wide: _WideLayout(viewModel: viewModel, onStart: _start),
            fallback: phone,
          ),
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
        // A question pack brings its own questions.
        if (viewModel.packId == null) ...<Widget>[
          CategoryPicker(viewModel: viewModel),
          SizedBox(height: spacing.lg),
          DifficultyPicker(viewModel: viewModel),
          SizedBox(height: spacing.lg),
          AmountPicker(viewModel: viewModel),
          SizedBox(height: spacing.md),
        ],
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
              if (viewModel.packId == null) ...<Widget>[
                CategoryPicker(viewModel: viewModel),
                SizedBox(height: spacing.lg),
                DifficultyPicker(viewModel: viewModel),
                SizedBox(height: spacing.lg),
                AmountPicker(viewModel: viewModel),
              ],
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
