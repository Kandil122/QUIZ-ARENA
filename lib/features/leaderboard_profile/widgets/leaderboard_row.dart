import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../domain/models/leaderboard_entry.dart';

/// One ranked player. The current player's row is tinted and labelled
/// "You", so it stands out without relying on colour alone.
class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({
    required this.entry,
    required this.isCurrentPlayer,
    super.key,
  });

  final LeaderboardEntry entry;
  final bool isCurrentPlayer;

  static final NumberFormat _points = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final foreground = isCurrentPlayer
        ? colors.onPrimaryContainer
        : colors.onSurface;
    final points = _points.format(entry.points);

    return Semantics(
      label:
          'Rank ${entry.rank}, ${entry.nickname}'
          '${isCurrentPlayer ? ', you' : ''}, $points points',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isCurrentPlayer ? colors.primaryContainer : colors.surface,
          borderRadius: BorderRadius.circular(radii.md),
          border: Border.all(
            color: isCurrentPlayer ? colors.primary : colors.outlineVariant,
            width: isCurrentPlayer ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm + spacing.xs,
          ),
          child: Row(
            children: <Widget>[
              RankBadge(rank: entry.rank),
              SizedBox(width: spacing.md),
              CircleAvatar(
                radius: 18,
                backgroundColor: isCurrentPlayer
                    ? colors.primary
                    : colors.surfaceContainerHighest,
                foregroundColor: isCurrentPlayer
                    ? colors.onPrimary
                    : colors.onSurfaceVariant,
                child: Text(
                  entry.nickname.characters.first.toUpperCase(),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        entry.nickname,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
                    if (isCurrentPlayer) ...<Widget>[
                      SizedBox(width: spacing.sm),
                      _YouChip(),
                    ],
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              Text(
                points,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: foreground,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              SizedBox(width: spacing.xs),
              Text(
                'pts',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isCurrentPlayer
                      ? colors.onPrimaryContainer
                      : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YouChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(radii.sm),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs / 2,
        ),
        child: Text(
          'You',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onPrimary,
          ),
        ),
      ),
    );
  }
}

/// The rank number. The top three get a filled trophy badge in the
/// theme's primary, secondary and tertiary colours.
class RankBadge extends StatelessWidget {
  const RankBadge({required this.rank, super.key});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final podium = switch (rank) {
      1 => (colors.primary, colors.onPrimary),
      2 => (colors.secondary, colors.onSecondary),
      3 => (colors.tertiary, colors.onTertiary),
      _ => null,
    };

    return SizedBox.square(
      dimension: 36,
      child: podium == null
          ? Center(
              child: Text(
                '$rank',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: podium.$1,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '$rank',
                  style: theme.textTheme.titleSmall?.copyWith(color: podium.$2),
                ),
              ),
            ),
    );
  }
}
