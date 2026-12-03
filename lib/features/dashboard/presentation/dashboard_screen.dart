import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/routes.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/widgets/animations.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../core/widgets/teacher_pin_gate.dart';
import '../../../data/providers.dart';
import '../../content/application/content_providers.dart';
import '../../content/application/level_status.dart';
import '../../content/domain/challenge_content.dart';
import '../../gamification/application/gamification_controller.dart';
import '../../gamification/presentation/gamification_widgets.dart';
import '../../levels/presentation/widgets/level_path_map.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/box_progress.dart';
import '../../session/application/session_controller.dart';
import '../../studio/presentation/secret_studio_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool pinReady =
        ref.watch(teacherPinConfiguredProvider).value ?? false;
    final AsyncValue<ContentLibrary> content = ref.watch(
      contentLibraryProvider,
    );
    final List<BoxProgress> progress =
        ref.watch(studentProgressProvider).value ?? const <BoxProgress>[];
    final GamificationState gamification =
        ref.watch(gamificationProvider).value ?? const GamificationState();
    final String studentName =
        ref.watch(sessionProvider).value?.displayName ?? 'Student';

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () => context.push(AppRoutes.teacher),
          child: const Text(AppConstants.appName),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(child: XpBadge(xp: gamification.xp)),
          ),
          IconButton(
            onPressed: () => context.push(AppRoutes.achievements),
            tooltip: 'Achievements',
            icon: const Icon(Icons.emoji_events_outlined),
          ),
          IconButton(
            onPressed: () => _showAbout(context),
            tooltip: 'About this app',
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: !pinReady
                ? const TeacherPinGate()
                : content.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (Object error, StackTrace stackTrace) =>
                        AppErrorView(
                          title: 'Challenge content could not be read',
                          message:
                              'The bundled level files could not be loaded.',
                          details: '$error\n\n$stackTrace',
                          onRetry: () => ref.invalidate(contentLibraryProvider),
                          retryLabel: 'Reload content',
                        ),
                    data: (ContentLibrary library) {
                      final List<LevelStatus> statuses = buildLevelStatuses(
                        library: library,
                        progress: progress,
                      );
                      return _ReadyView(
                        statuses: statuses,
                        gamification: gamification,
                        studentName: studentName,
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('About ${AppConstants.appName}'),
        content: const Text(
          'A classroom-friendly coding puzzle game. '
          'Students solve CSS challenges in mystery tiles. '
          'A teacher must set the PIN before any level can start.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ReadyView extends StatelessWidget {
  const _ReadyView({
    required this.statuses,
    required this.gamification,
    required this.studentName,
  });

  final List<LevelStatus> statuses;
  final GamificationState gamification;
  final String studentName;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    final bool anyContent = statuses.any(
      (LevelStatus status) => status.hasContent,
    );
    final int clearedLevels = statuses
        .where((LevelStatus status) => status.isCleared)
        .length;
    final LevelStatus? start = _startLevel(statuses);
    // The secret studio unlocks once at least this many boxes are solved in
    // every level, so it is reachable before a level is fully cleared.
    const int studioBoxGoal = 3;
    final bool studioUnlocked =
        statuses.isNotEmpty &&
        statuses.every(
          (LevelStatus status) =>
              status.hasContent &&
              status.completedBoxes >=
                  (status.totalBoxes < studioBoxGoal
                      ? status.totalBoxes
                      : studioBoxGoal),
        );

    if (!anyContent) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.inventory_2_outlined, size: 72, color: game.locked),
          const SizedBox(height: 20),
          Text(
            'No challenge packs installed',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Add the level files to start playing.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FadeSlideIn(
          child: _HeroHeader(studentName: studentName, xp: gamification.xp),
        ),
        const SizedBox(height: 24),
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 24, 14, 18),
              child: Column(
                children: <Widget>[
                  LevelPathMap(
                    statuses: statuses,
                    onLevelTap: (LevelStatus status) =>
                        context.push(AppRoutes.levelPath(status.number)),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '$clearedLevels of 6 levels cleared',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.04,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (studioUnlocked) ...<Widget>[
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 240),
            child: SecretStudioCard(
              onOpen: () => context.push(AppRoutes.studio),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: Duration(milliseconds: studioUnlocked ? 360 : 240),
          child: AchievementsPanel(
            state: gamification,
            onOpen: () => context.push(AppRoutes.achievements),
          ),
        ),
        const SizedBox(height: 28),
        FadeSlideIn(
          delay: const Duration(milliseconds: 360),
          child: Column(
            children: <Widget>[
              FilledButton.icon(
                onPressed: start == null
                    ? null
                    : () => context.push(AppRoutes.levelPath(start.number)),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Start Level ${start?.number ?? 1}'),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => context.push(AppRoutes.levels),
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Choose a level'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  LevelStatus? _startLevel(List<LevelStatus> statuses) {
    for (final LevelStatus status in statuses) {
      if (status.canPlay && !status.isCleared) {
        return status;
      }
    }
    for (final LevelStatus status in statuses) {
      if (status.canPlay) {
        return status;
      }
    }
    return null;
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.studentName, required this.xp});

  final String studentName;
  final int xp;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);
    final List<Color> colors = game.mysteryGradient.colors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.first.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.sports_esports_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Hi, $studentName!',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Crack the tile. Code the answer.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Icon(Icons.star_rounded, color: Colors.white, size: 22),
              const SizedBox(height: 2),
              AnimatedCount(
                value: xp,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'XP',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
