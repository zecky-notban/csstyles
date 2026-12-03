import 'dart:math';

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
import '../../gamification/application/gamification_controller.dart';
import '../../progress/application/active_attempt_controller.dart';
import '../../progress/application/box_usage_controller.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/active_attempt.dart';
import '../../progress/domain/box_progress.dart';
import '../../progress/domain/level_box_usage.dart';
import '../../session/application/session_controller.dart';
import '../../teacher/presentation/teacher_pin_dialog.dart';
import 'mystery_block.dart';

class LevelBoxesScreen extends ConsumerWidget {
  const LevelBoxesScreen({required this.levelNumber, super.key});

  final int levelNumber;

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
    final Map<int, LevelBoxUsage> usageMap =
        ref.watch(boxUsageProvider).value ?? const <int, LevelBoxUsage>{};
    final bool pinReady =
        ref.watch(teacherPinConfiguredProvider).value ?? false;
    final ActiveAttempt? activeAttempt = ref.watch(activeAttemptProvider).value;

    if (!pinReady) {
      return Scaffold(
        appBar: _levelAppBar(context),
        body: const SafeArea(top: false, child: TeacherPinGate()),
      );
    }

    return Scaffold(
      appBar: _levelAppBar(context),
      body: SafeArea(
        top: false,
        child: content.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stackTrace) => AppErrorView(
            title: 'Challenge content could not be read',
            message: 'The bundled level files could not be loaded.',
            details: '$error\n\n$stackTrace',
            onRetry: () => ref.invalidate(contentLibraryProvider),
            retryLabel: 'Reload content',
          ),
          data: (ContentLibrary library) {
            final ChallengeLevel? level = library.level(levelNumber);
            if (level == null) {
              return AppErrorView(
                title: 'Level not installed',
                message:
                    'There is no challenge pack for Level $levelNumber yet. '
                    'Add the owner-supplied JSON file to install it.',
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

            final Map<String, BoxProgress> byBox = <String, BoxProgress>{
              for (final BoxProgress entry in progress)
                if (entry.levelNumber == level.number) entry.boxId: entry,
            };
            final Set<String> completedBoxIds = <String>{
              for (final MapEntry<String, BoxProgress> entry in byBox.entries)
                if (entry.value.completed) entry.key,
            };
            final int completedBoxes = level.boxes
                .where((MysteryBox box) => byBox[box.id]?.completed ?? false)
                .length;

            // Only unsolved boxes can hold a give-up, so solved boxes are
            // dropped before the level-wide limit is evaluated.
            final LevelBoxUsage usage =
                (usageMap[level.number] ?? LevelBoxUsage.empty(level.number))
                    .withoutCompleted(completedBoxIds);

            // An attempt left on a tile that is already cleared is stale,
            // even when the cleared tile belongs to another level. It must
            // never mark the tiles of this level as locked.
            final bool attemptTileCleared =
                activeAttempt != null &&
                progressState.hasValue &&
                progress.any(
                  (BoxProgress entry) =>
                      entry.completed &&
                      entry.levelNumber == activeAttempt.levelNumber &&
                      entry.boxId == activeAttempt.boxId,
                );
            final ActiveAttempt? attempt = attemptTileCleared
                ? null
                : activeAttempt;

            return _LevelBody(
              level: level,
              byBox: byBox,
              usage: usage,
              activeAttempt: attempt,
              completedBoxes: completedBoxes,
              nextLevel: library.level(level.number + 1),
              onResetLevel: () => _resetLevel(context, ref, level.number),
            );
          },
        ),
      ),
    );
  }

  PreferredSizeWidget _levelAppBar(BuildContext context) {
    return AppBar(
      title: Text('Level $levelNumber'),
      leading: Navigator.of(context).canPop()
          ? null
          : IconButton(
              onPressed: () => context.go(AppRoutes.levels),
              tooltip: 'Back to the level map',
              icon: const Icon(Icons.arrow_back_rounded),
            ),
      actions: <Widget>[
        IconButton(
          onPressed: () => context.go(AppRoutes.levels),
          tooltip: 'Choose another level',
          icon: const Icon(Icons.grid_view_rounded),
        ),
        IconButton(
          onPressed: () => context.go(AppRoutes.dashboard),
          tooltip: 'Home',
          icon: const Icon(Icons.home_rounded),
        ),
      ],
    );
  }

  Future<void> _resetLevel(
    BuildContext context,
    WidgetRef ref,
    int levelNumber,
  ) async {
    final bool approved = await requestTeacherPin(
      context,
      service: ref.read(teacherApprovalServiceProvider),
      title: 'Teacher reset',
      reason:
          'Enter the teacher PIN to reset Level $levelNumber so the student can '
          'choose tiles again.',
      confirmLabel: 'Reset level',
      cancelLabel: 'Cancel',
    );
    if (!approved || !context.mounted) {
      return;
    }
    final String? studentId = ref.read(sessionProvider).value?.id;
    if (studentId == null) {
      return;
    }
    await ref
        .read(boxUsageControllerProvider)
        .resetLevel(studentId: studentId, levelNumber: levelNumber);

    final activeAttempt = await ref
        .read(activeAttemptControllerProvider)
        .read(studentId);
    if (activeAttempt?.levelNumber == levelNumber) {
      await ref.read(activeAttemptControllerProvider).clear(studentId);
    }

    await ref.read(gamificationControllerProvider).markResetUsed(studentId);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Level $levelNumber reset. All tiles are available again.',
        ),
      ),
    );
  }
}

class _LevelBody extends StatelessWidget {
  const _LevelBody({
    required this.level,
    required this.byBox,
    required this.usage,
    required this.activeAttempt,
    required this.completedBoxes,
    required this.nextLevel,
    required this.onResetLevel,
  });

  final ChallengeLevel level;
  final Map<String, BoxProgress> byBox;
  final LevelBoxUsage usage;
  final ActiveAttempt? activeAttempt;
  final int completedBoxes;
  final ChallengeLevel? nextLevel;
  final VoidCallback onResetLevel;

  @override
  Widget build(BuildContext context) {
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
              _LevelIntro(
                level: level,
                usage: usage,
                completedBoxes: completedBoxes,
                nextLevel: nextLevel,
                onResetLevel: onResetLevel,
              ),
              const SizedBox(height: 28),
              _BlockField(
                level: level,
                byBox: byBox,
                usage: usage,
                activeAttempt: activeAttempt,
              ),
              const SizedBox(height: 18),
              const _BlockLegend(),
              const SizedBox(height: 18),
              Text(
                'Solve $kTilesToUnlockNextLevel tiles in this level to unlock '
                'the next one. If you give up on $kMaxBoxesPerLevel tiles, the '
                'level locks and no new tiles can be opened. A teacher can '
                'reset it.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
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

class _BlockLegend extends StatelessWidget {
  const _BlockLegend();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    // Same colours the blocks themselves are painted with, so the legend
    // dots match what a player sees on the field.
    final List<(Color, String)> items = <(Color, String)>[
      (BoxColors.available, 'Available'),
      (BoxColors.inProgress, 'In progress'),
      (BoxColors.cleared, 'Cleared'),
      (BoxColors.givenUp, 'Given up'),
      (BoxColors.locked, 'Locked'),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: <Widget>[
        for (final (Color color, String label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _LevelIntro extends StatelessWidget {
  const _LevelIntro({
    required this.level,
    required this.usage,
    required this.completedBoxes,
    required this.nextLevel,
    required this.onResetLevel,
  });

  final ChallengeLevel level;
  final LevelBoxUsage usage;
  final int completedBoxes;
  final ChallengeLevel? nextLevel;
  final VoidCallback onResetLevel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);
    final int unlockGoal = level.boxes.length < kTilesToUnlockNextLevel
        ? level.boxes.length
        : kTilesToUnlockNextLevel;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(level.cornerRadius),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
      ),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: game.mysteryGlow.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'LEVEL ${level.number}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: game.mysteryGlow,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.12,
                    ),
                  ),
                ),
                Text(
                  '${level.boxes.length} mystery '
                  'tile${level.boxes.length == 1 ? '' : 's'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (usage.isLocked ? scheme.error : game.inProgress)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'GIVE-UPS ${usage.giveUps}/$kMaxBoxesPerLevel',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: usage.isLocked ? scheme.error : game.inProgress,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.08,
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                  child: completedBoxes == 0
                      ? const SizedBox.shrink()
                      : Container(
                          key: ValueKey<int>(completedBoxes),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: game.completed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'SOLVED $completedBoxes',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: game.completed,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.08,
                            ),
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(level.title, style: theme.textTheme.headlineMedium),
            if (level.subtitle.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                level.subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: level.boxes.isEmpty
                          ? 0
                          : completedBoxes / level.boxes.length,
                    ),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder:
                        (BuildContext context, double value, Widget? child) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: value,
                              minHeight: 9,
                              backgroundColor: scheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                completedBoxes > 0
                                    ? game.completed
                                    : game.available,
                              ),
                            ),
                          );
                        },
                  ),
                ),
                const SizedBox(width: 14),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: Text(
                    '$completedBoxes of ${level.boxes.length} cleared',
                    key: ValueKey<int>(completedBoxes),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (completedBoxes >= unlockGoal && nextLevel != null) ...<Widget>[
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () =>
                      context.push(AppRoutes.levelPath(nextLevel!.number)),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text('Level ${nextLevel!.number} unlocked'),
                ),
              ),
            ],
            if (usage.isLocked) ...<Widget>[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.lock_outline_rounded, color: scheme.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'You gave up on $kMaxBoxesPerLevel tiles, so no new '
                        'tiles can be opened in this level. A teacher can '
                        'reset it so tiles can be chosen again.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: onResetLevel,
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Reset'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BlockField extends StatefulWidget {
  const _BlockField({
    required this.level,
    required this.byBox,
    required this.usage,
    required this.activeAttempt,
  });

  final ChallengeLevel level;
  final Map<String, BoxProgress> byBox;
  final LevelBoxUsage usage;
  final ActiveAttempt? activeAttempt;

  @override
  State<_BlockField> createState() => _BlockFieldState();
}

class _BlockFieldState extends State<_BlockField> {
  late List<MysteryBox> _boxes;

  @override
  void initState() {
    super.initState();
    _boxes = _shuffled(widget.level);
  }

  @override
  void didUpdateWidget(covariant _BlockField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level.number != widget.level.number) {
      _boxes = _shuffled(widget.level);
    }
  }

  List<MysteryBox> _shuffled(ChallengeLevel level) =>
      List<MysteryBox>.of(level.boxes)..shuffle(Random());

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.symmetric(
        horizontal: context.isCompact ? 16 : 28,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.level.cornerRadius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            game.mysteryGradient.colors.first.withValues(alpha: 0.12),
            game.mysteryGradient.colors.last.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(color: game.mysteryGlow.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: game.mysteryGlow,
              ),
              const SizedBox(width: 8),
              Text(
                'MYSTERY TILE FIELD',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: game.mysteryGlow,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double size = constraints.maxWidth < 420
                  ? 100
                  : constraints.maxWidth < 700
                  ? 118
                  : 136;
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 24,
                runSpacing: 24,
                children: <Widget>[
                  for (int index = 0; index < _boxes.length; index++)
                    _buildTile(context, index, size),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTile(BuildContext context, int index, double size) {
    final MysteryBox box = _boxes[index];
    final bool completed = widget.byBox[box.id]?.completed ?? false;
    final bool abandoned = widget.usage.isAbandoned(box.id);
    final bool opened = widget.usage.isOpened(box.id);
    final bool inProgress = opened && !abandoned && !completed;
    final bool locked =
        !opened && !completed && !abandoned && widget.usage.isLocked;
    final ActiveAttempt? activeAttempt = widget.activeAttempt;
    final bool isActiveBox =
        activeAttempt != null &&
        activeAttempt.levelNumber == widget.level.number &&
        activeAttempt.boxId == box.id;
    final bool blockedByActiveAttempt = activeAttempt != null && !isActiveBox;
    final bool canOpen =
        !completed && !abandoned && !locked && !blockedByActiveAttempt;

    final VoidCallback? onTap;
    if (isActiveBox) {
      onTap = () =>
          context.push(AppRoutes.editorPath(widget.level.number, box.id));
    } else if (blockedByActiveAttempt) {
      onTap = () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Finish or give up the tile you already opened before starting '
              'another one.',
            ),
          ),
        );
      };
    } else if (canOpen) {
      onTap = () =>
          context.push(AppRoutes.editorPath(widget.level.number, box.id));
    } else {
      onTap = null;
    }

    return FadeSlideIn(
      delay: Duration(milliseconds: index * 70),
      offset: const Offset(0, 0.14),
      child: _BlockTile(
        number: index + 1,
        box: box,
        size: size,
        radius: widget.level.cornerRadius,
        completed: completed,
        abandoned: abandoned,
        locked: locked || blockedByActiveAttempt,
        inProgress: inProgress,
        onTap: onTap,
      ),
    );
  }
}

class _BlockTile extends StatelessWidget {
  const _BlockTile({
    required this.number,
    required this.box,
    required this.size,
    required this.radius,
    required this.completed,
    required this.abandoned,
    required this.locked,
    required this.inProgress,
    required this.onTap,
  });

  final int number;
  final MysteryBox box;
  final double size;
  final double radius;
  final bool completed;
  final bool abandoned;
  final bool locked;
  final bool inProgress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final String? label;
    final Color labelColor;
    if (completed) {
      label = 'CLEARED';
      labelColor = BoxColors.cleared;
    } else if (abandoned) {
      label = 'GIVEN UP';
      labelColor = BoxColors.givenUp;
    } else if (locked) {
      label = 'LOCKED';
      labelColor = BoxColors.locked;
    } else if (inProgress) {
      label = 'IN PROGRESS';
      labelColor = BoxColors.inProgress;
    } else {
      // Unopened tiles stay unlabelled: their number is not shown.
      label = null;
      labelColor = BoxColors.availableText;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              MysteryBlock(
                number: number,
                box: box,
                revealed: inProgress,
                completed: completed,
                abandoned: abandoned,
                locked: locked,
                onTap: onTap,
                size: size,
                radius: radius,
              ),
              if (label != null) ...<Widget>[
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.4),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                  child: Text(
                    label,
                    key: ValueKey<String>(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: labelColor,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.08,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
