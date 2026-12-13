import 'package:flutter/material.dart';

import '../../../domain/models/game_config.dart';
import '../../game_shared/game_theme.dart';
import '../game_setup_view_model.dart';

/// Value used by the category dropdown for "any category".
const int _anyCategory = -1;

const Map<String?, String> _difficultyLabels = <String?, String>{
  null: 'Any',
  'easy': 'Easy',
  'medium': 'Medium',
  'hard': 'Hard',
};

class SetupSectionTitle extends StatelessWidget {
  const SetupSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({required this.viewModel, super.key});

  final GameSetupViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Category',
        border: OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          isExpanded: true,
          value: viewModel.categoryId ?? _anyCategory,
          items: <DropdownMenuItem<int>>[
            const DropdownMenuItem<int>(
              value: _anyCategory,
              child: Text('Any category'),
            ),
            for (final category in viewModel.categories)
              DropdownMenuItem<int>(
                value: category.id,
                child: Text(category.name),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            viewModel.selectCategory(value == _anyCategory ? null : value);
          },
        ),
      ),
    );
  }
}

class DifficultyPicker extends StatelessWidget {
  const DifficultyPicker({required this.viewModel, super.key});

  final GameSetupViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SetupSectionTitle('Difficulty'),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: <Widget>[
            for (final entry in _difficultyLabels.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: viewModel.difficulty == entry.key,
                onSelected: (_) => viewModel.selectDifficulty(entry.key),
              ),
          ],
        ),
      ],
    );
  }
}

class AmountPicker extends StatelessWidget {
  const AmountPicker({required this.viewModel, super.key});

  final GameSetupViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Number of questions', style: textTheme.titleMedium),
            Text('${viewModel.amount}', style: textTheme.titleMedium),
          ],
        ),
        Slider(
          value: viewModel.amount.toDouble(),
          min: GameConfig.minAmount.toDouble(),
          max: GameConfig.maxAmount.toDouble(),
          divisions: GameConfig.maxAmount - GameConfig.minAmount,
          label: '${viewModel.amount}',
          onChanged: (value) => viewModel.setAmount(value.round()),
        ),
      ],
    );
  }
}

class PlayersPicker extends StatelessWidget {
  const PlayersPicker({required this.viewModel, super.key});

  final GameSetupViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pass and play'),
          subtitle: const Text('2 to 4 players share this device'),
          value: viewModel.passAndPlay,
          onChanged: viewModel.setPassAndPlay,
        ),
        if (viewModel.passAndPlay) ...<Widget>[
          SizedBox(height: spacing.sm),
          Text(
            'Number of players',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          SizedBox(height: spacing.sm),
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(value: 2, label: Text('2')),
              ButtonSegment<int>(value: 3, label: Text('3')),
              ButtonSegment<int>(value: 4, label: Text('4')),
            ],
            selected: <int>{viewModel.playerCount},
            onSelectionChanged: (selection) =>
                viewModel.setPlayerCount(selection.first),
          ),
          SizedBox(height: spacing.md),
          for (var i = 0; i < viewModel.playerCount; i++)
            Padding(
              padding: EdgeInsets.only(bottom: spacing.sm),
              child: TextField(
                controller: viewModel.nameController(i),
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Player ${i + 1} name',
                  errorText: viewModel.nameError(i),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class StartGameButton extends StatelessWidget {
  const StartGameButton({
    required this.viewModel,
    required this.onStart,
    super.key,
  });

  final GameSetupViewModel viewModel;
  final ValueChanged<GameConfig> onStart;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: viewModel.canStart
          ? () => onStart(viewModel.buildConfig())
          : null,
      icon: const Icon(Icons.play_arrow),
      label: const Text('Start game'),
    );
  }
}
