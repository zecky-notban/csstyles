import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/animations.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../core/widgets/teacher_pin_gate.dart';
import '../../../data/providers.dart';
import '../../content/application/content_providers.dart';
import '../../content/application/level_status.dart';
import '../../content/domain/challenge_content.dart';
import '../../content/presentation/content_issue_card.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/box_progress.dart';
import '../../progress/domain/level_box_usage.dart';

class LevelSelectionScreen extends ConsumerWidget {
  const LevelSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ContentLibrary> content = ref.watch(
      contentLibraryProvider,
    );
    final List<BoxProgress> progress =
        ref.watch(studentProgressProvider).value ?? const <BoxProgress>[];
    final bool pinReady =
        ref.watch(teacherPinConfiguredProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Levels'),
        leading: Navigator.of(context).canPop()
            ? null
            : IconButton(
                onPressed: () => context.go(AppRoutes.dashboard),
                tooltip: 'Home',
                icon: const Icon(Icons.arrow_back_rounded),
              ),
        actions: <Widget>[
          IconButton(
            onPressed: () => context.go(AppRoutes.dashboard),
            tooltip: 'Home',
            icon: const Icon(Icons.home_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: !pinReady
            ? const TeacherPinGate()
            : content.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (Object error, StackTrace stackTrace) => AppErrorView(
                  title: 'Challenge content could not be read',
                  message:
                      'The bundled level files could not be loaded. No progress '
                      'has been changed.',
                  details: '$error\n\n$stackTrace',
                  onRetry: () => ref.invalidate(contentLibraryProvider),
                  retryLabel: 'Reload content',
                ),
                data: (ContentLibrary library) {
                  final List<LevelStatus> statuses = buildLevelStatuses(
                    library: library,
                    progress: progress,
                  );
                  return _LevelMap(library: library, statuses: statuses);
                },
              ),
      ),
    );
  }
}

class _LevelMap extends StatelessWidget {
  const _LevelMap({required this.library, required this.statuses});

  final ContentLibrary library;
  final List<LevelStatus> statuses;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<LevelStatus> installed = statuses
        .where((LevelStatus status) => status.hasContent)
        .toList(growable: false);
    final int clearedBoxes = installed.fold(
      0,
      (int total, LevelStatus status) => total + status.completedBoxes,
    );
    final int totalBoxes = installed.fold(
      0,
      (int total, LevelStatus status) => total + status.totalBoxes,
    );

    return SingleChildScrollView(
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
              _LevelHeader(
                installedLevels: installed.length,
                clearedBoxes: clearedBoxes,
                totalBoxes: totalBoxes,
              ),
              if (library.issues.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                ContentIssueCard(issues: library.issues),
              ],
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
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
                      for (int i = 0; i < statuses.length; i++)
                        SizedBox(
                          width: width,
                          height: 264,
                          child: FadeSlideIn(
                            delay: Duration(milliseconds: i * 70),
                            child: _LevelCard(
                              status: statuses[i],
                              onOpen: statuses[i].canPlay
                                  ? () => context.push(
                                      AppRoutes.levelPath(statuses[i].number),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(
                'Solve $kTilesToUnlockNextLevel tiles in a level to unlock '
                'the next level. Giving up on $kMaxBoxesPerLevel tiles locks a '
                'level so no new tiles can be opened — a teacher can reset it.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelHeader extends StatelessWidget {
  const _LevelHeader({
    required this.installedLevels,
    required this.clearedBoxes,
    required this.totalBoxes,
  });

  final int installedLevels;
  final int clearedBoxes;
  final int totalBoxes;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: context.isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _LevelHeaderText(theme: theme, scheme: scheme),
                  const SizedBox(height: 18),
                  _LevelHeaderStats(
                    installedLevels: installedLevels,
                    clearedBoxes: clearedBoxes,
                    totalBoxes: totalBoxes,
                    game: game,
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: _LevelHeaderText(theme: theme, scheme: scheme),
                  ),
                  const SizedBox(width: 24),
                  _LevelHeaderStats(
                    installedLevels: installedLevels,
                    clearedBoxes: clearedBoxes,
                    totalBoxes: totalBoxes,
                    game: game,
                  ),
                ],
              ),
      ),
    );
  }
}

class _LevelHeaderText extends StatelessWidget {
  const _LevelHeaderText({required this.theme, required this.scheme});

  final ThemeData theme;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Choose a level', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          'Six levels stand between you and the CSS vault. Solve '
          '$kTilesToUnlockNextLevel tiles in a level to open the path '
          'forward.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LevelHeaderStats extends StatelessWidget {
  const _LevelHeaderStats({
    required this.installedLevels,
    required this.clearedBoxes,
    required this.totalBoxes,
    required this.game,
  });

  final int installedLevels;
  final int clearedBoxes;
  final int totalBoxes;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        _StatPill(
          icon: Icons.grid_view_rounded,
          label: '$installedLevels of 6 packs',
          color: game.available,
        ),
        _StatPill(
          icon: Icons.inventory_2_outlined,
          label: '$clearedBoxes of $totalBoxes tiles',
          color: game.inProgress,
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 7),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.status, this.onOpen});

  final LevelStatus status;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);
    final _LevelVisual visual = _visualFor(status, game);
    final bool hidden = status.hasContent && !status.isUnlocked;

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
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: visual.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: visual.color.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(visual.icon, color: visual.color, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Level ${status.number}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.08,
                      ),
                    ),
                  ),
                  _StatusChip(label: visual.label, color: visual.color),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                hidden ? '???' : (status.level?.title ?? 'Awaiting content'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: status.canPlay
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hidden
                    ? 'Solve $kTilesToUnlockNextLevel tiles in the previous '
                          'level to reveal this level.'
                    : (status.level?.subtitle ??
                          'This level pack has not been installed yet.'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 14),
              _LevelProgress(status: status, color: visual.color),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      status.lockReason ??
                          '${status.completedBoxes} of ${status.totalBoxes} '
                              'tiles cleared',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: status.canPlay
                            ? visual.color
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (status.canPlay)
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: visual.color,
                    )
                  else
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  _LevelVisual _visualFor(LevelStatus status, GameTheme game) {
    if (!status.hasContent) {
      return _LevelVisual(
        color: game.locked,
        icon: Icons.inventory_2_outlined,
        label: 'No content',
      );
    }
    if (status.isComplete) {
      return _LevelVisual(
        color: game.completed,
        icon: Icons.verified_rounded,
        label: 'Complete',
      );
    }
    if (!status.isUnlocked) {
      return _LevelVisual(
        color: game.locked,
        icon: Icons.lock_outline_rounded,
        label: 'Locked',
      );
    }
    if (status.completedBoxes > 0) {
      return _LevelVisual(
        color: game.inProgress,
        icon: Icons.play_circle_outline_rounded,
        label: 'In progress',
      );
    }
    return _LevelVisual(
      color: game.available,
      icon: Icons.grid_view_rounded,
      label: 'Ready',
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _LevelProgress extends StatelessWidget {
  const _LevelProgress({required this.status, required this.color});

  final LevelStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: status.completion,
            minHeight: 7,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _LevelVisual {
  const _LevelVisual({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;
}
