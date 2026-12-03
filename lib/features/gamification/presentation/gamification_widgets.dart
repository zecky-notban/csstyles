import 'package:flutter/material.dart';

import '../../../core/theme/game_theme.dart';
import '../../../core/widgets/animations.dart';
import '../application/gamification_controller.dart';
import '../domain/gamification.dart';

class XpBadge extends StatelessWidget {
  const XpBadge({required this.xp, super.key});

  final int xp;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.star_rounded,
            size: 16,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 5),
          AnimatedCount(
            value: xp,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: scheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            'XP',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: scheme.onSecondaryContainer.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dashboard entry point for the badge collection. Badges are separate from
/// XP, so this card only shows how many are unlocked.
class AchievementsPanel extends StatelessWidget {
  const AchievementsPanel({required this.state, this.onOpen, super.key});

  final GamificationState state;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);
    final int unlockedCount = state.unlocked.length;
    final double progress = kAchievements.isEmpty
        ? 0
        : unlockedCount / kAchievements.length;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.emoji_events_rounded, size: 20, color: game.xp),
                  const SizedBox(width: 8),
                  Text('Achievements', style: theme.textTheme.titleMedium),
                  const Spacer(),
                  Text(
                    '$unlockedCount / ${kAchievements.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Collect badges for the tiles and levels you finish. '
                'Badges never give XP.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: scheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(game.xp),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Text(
                    onOpen == null ? 'Badge collection' : 'View all badges',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: onOpen == null
                          ? scheme.onSurfaceVariant
                          : scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (onOpen != null) ...<Widget>[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
