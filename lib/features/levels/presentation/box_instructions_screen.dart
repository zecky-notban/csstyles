import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../content/application/content_providers.dart';
import '../../content/application/level_status.dart';
import '../../content/domain/challenge_content.dart';
import '../../progress/application/active_attempt_controller.dart';
import '../../progress/application/box_usage_controller.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/active_attempt.dart';
import '../../progress/domain/box_progress.dart';
import '../../progress/domain/level_box_usage.dart';

class BoxInstructionsScreen extends ConsumerWidget {
  const BoxInstructionsScreen({
    required this.levelNumber,
    required this.boxId,
    super.key,
  });

  final int levelNumber;
  final String boxId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ContentLibrary> content = ref.watch(
      contentLibraryProvider,
    );
    final AsyncValue<List<BoxProgress>> progressState = ref.watch(
      studentProgressProvider,
    );
    final List<BoxProgress> progress =
        progressState.value ?? const <BoxProgress>[];
    final LevelBoxUsage usage =
        ref.watch(boxUsageProvider).value?[levelNumber] ??
        LevelBoxUsage.empty(levelNumber);
    final ActiveAttempt? activeAttempt = ref.watch(activeAttemptProvider).value;
    // An attempt left on a box that was already cleared must not block the
    // other boxes in the level.
    final bool attemptBoxCompleted =
        activeAttempt != null &&
        progress.any(
          (BoxProgress entry) =>
              entry.completed &&
              entry.levelNumber == activeAttempt.levelNumber &&
              entry.boxId == activeAttempt.boxId,
        );
    final bool blockedByActiveAttempt =
        activeAttempt != null &&
        !attemptBoxCompleted &&
        (activeAttempt.locked ||
            activeAttempt.levelNumber != levelNumber ||
            activeAttempt.boxId != boxId);
    final bool completed = progress.any(
      (BoxProgress entry) =>
          entry.levelNumber == levelNumber &&
          entry.boxId == boxId &&
          entry.completed,
    );
    final ContentLibrary? library = content.value;
    final bool unlocked =
        library == null ||
        isLevelUnlocked(
          levelNumber: levelNumber,
          progress: progress,
          library: library,
        );
    final bool canStart =
        !blockedByActiveAttempt &&
        unlocked &&
        !usage.isAbandoned(boxId) &&
        !completed;

    return Scaffold(
      appBar: AppBar(title: const Text('Challenge brief')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: content.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stackTrace) => AppErrorView(
            title: 'Challenge could not be loaded',
            message: 'The bundled level file could not be read.',
            details: '$error\n\n$stackTrace',
            onRetry: () => ref.invalidate(contentLibraryProvider),
            retryLabel: 'Reload content',
          ),
          data: (ContentLibrary library) {
            final ChallengeLevel? level = library.level(levelNumber);
            final MysteryBox? box = level?.box(boxId);
            if (level == null || box == null) {
              return AppErrorView(
                title: 'Challenge not found',
                message:
                    'This tile is not in the installed content. It may have '
                    'been renamed or removed.',
                onRetry: () => ref.invalidate(contentLibraryProvider),
                retryLabel: 'Reload content',
              );
            }

            if (progressState.hasValue &&
                !isLevelUnlocked(
                  levelNumber: level.number,
                  progress: progress,
                  library: library,
                )) {
              return AppErrorView(
                title: 'Level locked',
                message:
                    'Solve $kTilesToUnlockNextLevel tiles in Level '
                    '${level.number - 1} to unlock this level.',
                onRetry: () => context.go(AppRoutes.levels),
                retryLabel: 'Back to the level map',
              );
            }

            if (activeAttempt != null &&
                !attemptBoxCompleted &&
                (activeAttempt.locked ||
                    activeAttempt.levelNumber != level.number ||
                    activeAttempt.boxId != box.id)) {
              final bool locked = activeAttempt.locked;
              return AppErrorView(
                title: locked ? 'Tile locked' : 'Another tile is open',
                message: locked
                    ? 'You left the app while solving Level '
                          '${activeAttempt.levelNumber}. A teacher must enter '
                          'the PIN before you can keep coding.'
                    : 'Finish or give up the tile you already opened before '
                          'starting another one.',
                onRetry: () => context.go(
                  locked
                      ? AppRoutes.levelPath(activeAttempt.levelNumber)
                      : AppRoutes.editorPath(
                          activeAttempt.levelNumber,
                          activeAttempt.boxId,
                        ),
                ),
                retryLabel: locked ? 'Back to the level map' : 'Open my tile',
              );
            }

            if (usage.isAbandoned(box.id)) {
              return AppErrorView(
                title: 'Tile given up',
                message:
                    'This tile was given up earlier, so it cannot be opened '
                    'again. Pick another tile in this level.',
                onRetry: () => context.go(AppRoutes.levelPath(level.number)),
                retryLabel: 'Back to the tiles',
              );
            }

            BoxProgress? result;
            for (final BoxProgress entry in progress) {
              if (entry.levelNumber == level.number && entry.boxId == box.id) {
                result = entry;
                break;
              }
            }

            return _BriefBody(level: level, box: box, progress: result);
          },
        ),
      ),
      bottomNavigationBar: completed
          ? _StartBar(
              label: 'Back to the tiles',
              icon: Icons.grid_view_rounded,
              hint: 'You already cleared this tile.',
              onPressed: () => context.go(AppRoutes.levelPath(levelNumber)),
            )
          : canStart
          ? _StartBar(
              onPressed: () =>
                  context.push(AppRoutes.editorPath(levelNumber, boxId)),
            )
          : null,
    );
  }
}

class _BriefBody extends StatelessWidget {
  const _BriefBody({required this.level, required this.box, this.progress});

  final ChallengeLevel level;
  final MysteryBox box;
  final BoxProgress? progress;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: context.isCompact ? 16 : 32,
        vertical: 24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          _Pill(
                            label: 'LEVEL ${level.number}',
                            color: game.mysteryGlow,
                          ),
                          _Pill(label: 'MYSTERY TILE', color: game.available),
                          if (progress?.completed ?? false)
                            _Pill(label: 'CLEARED', color: game.completed),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(box.title, style: theme.textTheme.headlineMedium),
                      const SizedBox(height: 8),
                      Text(
                        box.teaser,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          _InfoPill(
                            icon: Icons.checklist_rounded,
                            label: '${box.checks.length} checks',
                            color: game.inProgress,
                          ),
                          _InfoPill(
                            icon: Icons.emoji_events_rounded,
                            label: 'XP reward',
                            color: game.xp,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _BriefCard(box: box),
              const SizedBox(height: 20),
              _InstructionsCard(box: box, game: game),
              const SizedBox(height: 20),
              _ChecksCard(box: box, game: game),
              const SizedBox(height: 20),
              _StarterFilesCard(box: box, game: game),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({required this.box});

  final MysteryBox box;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('The mission', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              box.brief,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstructionsCard extends StatelessWidget {
  const _InstructionsCard({required this.box, required this.game});

  final MysteryBox box;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    if (box.instructions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('How to solve it', style: theme.textTheme.titleMedium),
            const SizedBox(height: 14),
            for (int index = 0; index < box.instructions.length; index++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: index == box.instructions.length - 1 ? 0 : 14,
                ),
                child: box.instructions[index].isSubtitle
                    ? _SectionSubtitle(
                        text: box.instructions[index].text,
                        color: game.available,
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: game.available.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${_stepNumberAt(box.instructions, index)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: game.available,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              box.instructions[index].text,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.5,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A "How to solve" subtitle: its own text, never a numbered step and never
/// a generic heading label.
/// Steps are numbered on their own, so a subtitle never leaves a gap in the
/// numbering of the steps around it.
int _stepNumberAt(List<SolveInstruction> instructions, int index) =>
    instructions
        .take(index + 1)
        .where((SolveInstruction step) => !step.isSubtitle)
        .length;

class _SectionSubtitle extends StatelessWidget {
  const _SectionSubtitle({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.02,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChecksCard extends StatelessWidget {
  const _ChecksCard({required this.box, required this.game});

  final MysteryBox box;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('What gets checked', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'The preview reports computed styles. Color values are compared '
              'as computed rgb() values.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            for (int index = 0; index < box.checks.length; index++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: index == box.checks.length - 1 ? 0 : 12,
                ),
                child: _CheckRow(
                  number: index + 1,
                  check: box.checks[index],
                  game: game,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.number,
    required this.check,
    required this.game,
  });

  final int number;
  final StyleCheck check;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.radio_button_checked_rounded,
                  size: 16,
                  color: game.available,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '$number. ${check.label}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _CodeChip(label: check.selector),
              _CodeChip(label: check.property),
              _CodeChip(label: check.expected),
            ],
          ),
        ],
      ),
    );
  }
}

class _StarterFilesCard extends StatelessWidget {
  const _StarterFilesCard({required this.box, required this.game});

  final MysteryBox box;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Starter files', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'These files will open in the editor. Read them now to plan your '
              'CSS.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            _CodePanel(label: 'index.html', code: box.starterHtml, game: game),
            const SizedBox(height: 12),
            _CodePanel(label: 'styles.css', code: box.starterCss, game: game),
          ],
        ),
      ),
    );
  }
}

class _CodePanel extends StatelessWidget {
  const _CodePanel({
    required this.label,
    required this.code,
    required this.game,
  });

  final String label;
  final String code;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.description_outlined, size: 16, color: game.available),
            const SizedBox(width: 7),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: game.available,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: game.editorBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: game.editorSurface.withValues(alpha: 0.25),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              code,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.55,
                color: Color(0xFFD8D8F0),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StartBar extends StatelessWidget {
  const _StartBar({
    required this.onPressed,
    this.label = 'Start coding',
    this.icon = Icons.code_rounded,
    this.hint =
        'Checks run offline as you type, and your progress is '
        'saved to this profile.',
  });

  final VoidCallback onPressed;
  final String label;
  final IconData icon;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Row(
              children: <Widget>[
                FilledButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon),
                  label: Text(label),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.08,
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _CodeChip extends StatelessWidget {
  const _CodeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11.5,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}
