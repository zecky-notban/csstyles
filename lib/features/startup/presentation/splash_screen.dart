import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/routes.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../services/startup_service.dart';
import '../../profiles/domain/student_profile.dart';
import '../../progress/application/active_attempt_controller.dart';
import '../../progress/application/progress_providers.dart';
import '../../progress/domain/active_attempt.dart';
import '../../progress/domain/box_progress.dart';
import '../../session/application/session_controller.dart';
import '../application/startup_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  late final Animation<double> _scale;
  late final Animation<double> _fade;
  Timer? _minimumTimer;
  bool _minimumElapsed = false;
  bool _navigated = false;
  bool _reducedMotionApplied = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _scale = Tween<double>(
      begin: 0.86,
      end: 1,
    ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));
    _fade = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0, 0.7, curve: Curves.easeOut),
    );
    unawaited(_entrance.forward());
    _startMinimumTimer();
  }

  void _startMinimumTimer() {
    _minimumTimer?.cancel();
    _minimumTimer = Timer(AppConstants.minimumSplashDuration, () {
      if (!mounted) {
        return;
      }
      setState(() => _minimumElapsed = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_reducedMotionApplied &&
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      _reducedMotionApplied = true;
      _entrance.value = 1;
    }
  }

  @override
  void dispose() {
    _minimumTimer?.cancel();
    _entrance.dispose();
    super.dispose();
  }

  void _retry() {
    _navigated = false;
    _minimumElapsed = false;
    _startMinimumTimer();
    ref.invalidate(startupReportProvider);
    ref.invalidate(sessionProvider);
    setState(() {});
  }

  void _maybeNavigate(
    AsyncValue<StartupReport> startup,
    AsyncValue<StudentProfile?> session,
    AsyncValue<ActiveAttempt?> attemptState,
    AsyncValue<List<BoxProgress>> progressState,
  ) {
    if (_navigated || !_minimumElapsed) {
      return;
    }
    final StartupReport? report = startup.asData?.value;
    if (report == null || report.hasFailures) {
      return;
    }
    if (session.isLoading || session.hasError) {
      return;
    }
    if (session.value != null && attemptState.isLoading) {
      return;
    }

    final ActiveAttempt? attempt = attemptState.value;
    // Whether a pending attempt was left on a tile that is already cleared.
    if (attempt != null && progressState.isLoading) {
      return;
    }
    final bool attemptTileCleared =
        attempt != null &&
        (progressState.value ?? const <BoxProgress>[]).any(
          (BoxProgress entry) =>
              entry.completed &&
              entry.levelNumber == attempt.levelNumber &&
              entry.boxId == attempt.boxId,
        );

    _navigated = true;
    final String target;
    if (session.value == null) {
      target = AppRoutes.profiles;
    } else if (attempt?.locked == true && !attemptTileCleared) {
      target = AppRoutes.levelPath(attempt!.levelNumber);
    } else {
      target = AppRoutes.dashboard;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.go(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);
    final AsyncValue<StartupReport> startup = ref.watch(startupReportProvider);
    final AsyncValue<StudentProfile?> session = ref.watch(sessionProvider);
    final AsyncValue<ActiveAttempt?> attemptState = ref.watch(
      activeAttemptProvider,
    );
    final AsyncValue<List<BoxProgress>> progressState = ref.watch(
      studentProgressProvider,
    );
    _maybeNavigate(startup, session, attemptState, progressState);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.15,
            colors: <Color>[
              game.mysteryGlow.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.20 : 0.12,
              ),
              scheme.surface,
              scheme.surface,
            ],
            stops: const <double>[0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 64,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          FadeTransition(
                            opacity: _fade,
                            child: ScaleTransition(
                              scale: _scale,
                              child: const AppLogo(size: 112),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            AppConstants.appName,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.tagline,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 36),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            child: _buildStatus(startup, session),
                          ),
                          const SizedBox(height: 40),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(
                                Icons.wifi_off_rounded,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'No internet connection required',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatus(
    AsyncValue<StartupReport> startup,
    AsyncValue<StudentProfile?> session,
  ) {
    final StartupReport? report = startup.asData?.value;

    if (startup.isLoading) {
      return _StatusLine(
        key: const ValueKey<String>('loading'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 12),
            Text(
              'Running local checks…',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    if (report == null) {
      return _StartupProblem(
        key: const ValueKey<String>('error'),
        title: 'Startup checks failed',
        messages: <String>[
          startup.error?.toString() ?? 'The checks could not be completed.',
        ],
        details: startup.stackTrace?.toString(),
        onRetry: _retry,
      );
    }

    if (report.hasFailures) {
      return _StartupProblem(
        key: const ValueKey<String>('failures'),
        title: 'Startup checks failed',
        messages: report.failedChecks
            .map((StartupCheck check) => '${check.name}: ${check.detail}')
            .toList(growable: false),
        onRetry: _retry,
      );
    }

    if (session.hasError) {
      return _StartupProblem(
        key: const ValueKey<String>('profile-error'),
        title: 'Local profiles could not be opened',
        messages: <String>[
          session.error?.toString() ?? 'The local database is unavailable.',
        ],
        details: session.stackTrace?.toString(),
        onRetry: _retry,
      );
    }

    if (session.isLoading) {
      return _StatusLine(
        key: const ValueKey<String>('profile-loading'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 12),
            Text(
              'Opening local profiles…',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    final GameTheme game = GameTheme.of(context);
    final int warnings = report.warningCount;
    if (warnings > 0) {
      return _StatusLine(
        key: const ValueKey<String>('ready-warnings'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.info_outline_rounded, size: 20, color: game.inProgress),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                warnings == 1
                    ? 'Workspace ready · 1 content warning'
                    : 'Workspace ready · $warnings content warnings',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: game.inProgress,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _StatusLine(
      key: const ValueKey<String>('ready'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.verified_rounded, size: 20, color: game.completed),
          const SizedBox(width: 10),
          Text(
            'Offline workspace ready',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: game.completed, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(liveRegion: true, child: child);
  }
}

class _StartupProblem extends StatelessWidget {
  const _StartupProblem({
    required this.title,
    required this.messages,
    required this.onRetry,
    this.details,
    super.key,
  });

  final String title;
  final List<String> messages;
  final String? details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Card(
      color: scheme.errorContainer.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.error.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.error_outline_rounded, color: scheme.error),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final String message in messages)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (details != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                details!,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry checks'),
            ),
          ],
        ),
      ),
    );
  }
}
