import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/game_theme.dart';
import '../../../core/utils/responsive.dart';
import '../application/gamification_controller.dart';
import '../domain/gamification.dart';

/// Badge collection. Separate from XP: nothing here changes a student's XP.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GamificationState state =
        ref.watch(gamificationProvider).value ?? const GamificationState();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    final int unlocked = kAchievements
        .where((Achievement a) => state.achievements.contains(a.id))
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: context.isCompact ? 16 : 32,
            vertical: 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.emoji_events_rounded,
                                color: game.xp,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Badge collection',
                                  style: theme.textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                '$unlocked of ${kAchievements.length}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Badges record what you finish. They never give '
                            'XP — XP only comes from solving tiles.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: kAchievements.isEmpty
                                  ? 0
                                  : unlocked / kAchievements.length,
                              minHeight: 9,
                              backgroundColor: scheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                game.xp,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final int columns = constraints.maxWidth >= 900
                              ? 3
                              : constraints.maxWidth >= 600
                              ? 2
                              : 1;
                          const double spacing = 16;
                          final double width =
                              (constraints.maxWidth - spacing * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: <Widget>[
                              for (int i = 0; i < kAchievements.length; i++)
                                SizedBox(
                                  width: width,
                                  child: _AchievementCard(
                                    achievement: kAchievements[i],
                                    index: i,
                                    state: state,
                                  ),
                                ),
                            ],
                          );
                        },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.achievement,
    required this.index,
    required this.state,
  });

  final Achievement achievement;
  final int index;
  final GamificationState state;

  static const List<Color> _badgeColors = <Color>[
    Color(0xFFE52521),
    Color(0xFF2E9E4F),
    Color(0xFFF5A300),
    Color(0xFF6C4DF6),
    Color(0xFF0077B6),
    Color(0xFFD81B60),
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool unlocked = state.achievements.contains(achievement.id);
    final int raw = achievementProgress(state, achievement.id);
    final int progress = raw > achievement.target ? achievement.target : raw;
    final bool showProgress = achievement.target > 1 && !unlocked;
    final Color badgeColor = _badgeColors[index % _badgeColors.length];
    final Color lockedColor = scheme.outline;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: unlocked
                          ? <Color>[
                              badgeColor,
                              Color.lerp(badgeColor, Colors.black, 0.28)!,
                            ]
                          : <Color>[
                              scheme.surfaceContainerHighest,
                              scheme.surfaceContainerHighest,
                            ],
                    ),
                    border: Border.all(
                      color: unlocked
                          ? badgeColor.withValues(alpha: 0.55)
                          : scheme.outlineVariant,
                    ),
                  ),
                  child: Icon(
                    achievement.icon,
                    size: 28,
                    color: unlocked ? Colors.white : lockedColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        achievement.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: unlocked
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          Icon(
                            unlocked
                                ? Icons.verified_rounded
                                : Icons.lock_outline_rounded,
                            size: 14,
                            color: unlocked ? badgeColor : lockedColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            unlocked ? 'Unlocked' : 'Locked',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: unlocked ? badgeColor : lockedColor,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.05,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              achievement.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            if (showProgress) ...<Widget>[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: achievement.target == 0
                      ? 0
                      : progress / achievement.target,
                  minHeight: 7,
                  backgroundColor: scheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$progress / ${achievement.target}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
