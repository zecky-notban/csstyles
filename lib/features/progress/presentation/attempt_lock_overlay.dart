import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/routes.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/widgets/preview_coverage.dart';
import '../../../app/router.dart';
import '../../../data/providers.dart';
import '../../content/application/content_providers.dart';
import '../../content/domain/challenge_content.dart';
import '../../exam/application/exam_mode_controller.dart';
import '../../gamification/application/gamification_controller.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../application/active_attempt_controller.dart';
import '../application/box_usage_controller.dart';
import '../application/progress_providers.dart';
import '../domain/active_attempt.dart';
import '../domain/box_progress.dart';
import '../domain/level_box_usage.dart';

/// Renders the lock screen above every route and dialog while an attempt is
/// locked, so navigation, deep links and back gestures cannot bypass it.
class AttemptLockGate extends ConsumerWidget {
  const AttemptLockGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Remove ghost attempts left on cleared tiles from storage as well, so
    // they cannot block tiles on other levels later.
    ref.watch(staleAttemptCleanupProvider);
    final ActiveAttempt? attempt = ref.watch(activeAttemptProvider).value;
    final List<BoxProgress> progress =
        ref.watch(studentProgressProvider).value ?? const <BoxProgress>[];
    // A cleared tile must never cover the app in a lock: a stale attempt left
    // on a solved tile is not worth a teacher PIN.
    final bool tileCleared =
        attempt != null &&
        progress.any(
          (BoxProgress entry) =>
              entry.completed &&
              entry.levelNumber == attempt.levelNumber &&
              entry.boxId == attempt.boxId,
        );
    final ActiveAttempt? locked = attempt?.locked == true && !tileCleared
        ? attempt
        : null;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Native web views paint above every Flutter layer, including this
        // lock screen, so tell them to step aside while the lock is shown.
        PreviewCoverage(covered: locked != null, child: child),
        if (locked != null)
          AttemptLockOverlay(
            key: ValueKey<String>(
              '${locked.levelNumber}:${locked.boxId}:'
              '${locked.startedAt.microsecondsSinceEpoch}',
            ),
            attempt: locked,
          ),
      ],
    );
  }
}

enum _LockStep { locked, enterPin, confirmGiveUp }

class AttemptLockOverlay extends StatelessWidget {
  const AttemptLockOverlay({required this.attempt, super.key});

  final ActiveAttempt attempt;

  @override
  Widget build(BuildContext context) {
    // The gate sits above the app's Navigator, so it has no Overlay of its
    // own. Text fields need one for their selection controls; provide a
    // dedicated overlay for the lock screen's PIN entry.
    return Overlay(
      initialEntries: <OverlayEntry>[
        OverlayEntry(builder: (_) => _LockScreen(attempt: attempt)),
      ],
    );
  }
}

class _LockScreen extends ConsumerStatefulWidget {
  const _LockScreen({required this.attempt});

  final ActiveAttempt attempt;

  @override
  ConsumerState<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<_LockScreen> {
  final TextEditingController _pinController = TextEditingController();
  _LockStep _step = _LockStep.locked;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _showPinEntry() {
    setState(() {
      _step = _LockStep.enterPin;
      _error = null;
    });
  }

  void _showGiveUpConfirmation() {
    setState(() {
      _step = _LockStep.confirmGiveUp;
      _error = null;
    });
  }

  void _backToLocked() {
    if (_busy) {
      return;
    }
    _pinController.clear();
    setState(() {
      _step = _LockStep.locked;
      _error = null;
    });
  }

  Future<void> _unlock() async {
    if (_busy) {
      return;
    }
    final String pin = _pinController.text.trim();
    if (pin.length != 6) {
      setState(() => _error = 'Enter the six-digit teacher PIN.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final bool approved = await ref
        .read(teacherApprovalServiceProvider)
        .verifyPin(pin);
    if (!mounted) {
      return;
    }
    if (!approved) {
      setState(() {
        _busy = false;
        _error = 'That PIN is not correct.';
      });
      return;
    }

    final StudentProfile? student = ref.read(sessionProvider).value;
    if (student == null) {
      setState(() => _busy = false);
      return;
    }

    // TEMPORARY cheat: the cheat PIN also pays out bonus XP.
    if (pin == AppConstants.cheatPin) {
      await ref
          .read(gamificationControllerProvider)
          .grantXp(studentId: student.id, amount: AppConstants.cheatXp);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cheat: +${AppConstants.cheatXp} XP'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }

    final ActiveAttempt attempt = widget.attempt;
    await ref.read(activeAttemptControllerProvider).unlock(student.id);
    if (!mounted) {
      return;
    }

    _dismissTransientRoutes();
    final GoRouter router = ref.read(routerProvider);
    final String target = AppRoutes.editorPath(
      attempt.levelNumber,
      attempt.boxId,
    );
    if (router.state.matchedLocation != target) {
      unawaited(router.push(target));
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _giveUp() async {
    if (_busy) {
      return;
    }
    final StudentProfile? student = ref.read(sessionProvider).value;
    if (student == null) {
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final ActiveAttempt attempt = widget.attempt;
    await ref
        .read(boxUsageControllerProvider)
        .markAbandoned(
          studentId: student.id,
          levelNumber: attempt.levelNumber,
          boxId: attempt.boxId,
        );
    await ref.read(examModeControllerProvider.notifier).endAttempt();
    await ref.read(activeAttemptControllerProvider).clear(student.id);
    if (!mounted) {
      return;
    }

    _dismissTransientRoutes();
    ref.read(routerProvider).go(AppRoutes.levelPath(attempt.levelNumber));
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  /// Dialogs and sheets are not GoRouter pages. Remove them so a stale dialog
  /// cannot reappear on top of the page once the lock is released.
  void _dismissTransientRoutes() {
    final NavigatorState? navigator = ref
        .read(routerProvider)
        .routerDelegate
        .navigatorKey
        .currentState;
    navigator?.popUntil((Route<dynamic> route) => route.settings is Page);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);
    final ActiveAttempt attempt = widget.attempt;
    final ChallengeLevel? level = ref
        .watch(contentLibraryProvider)
        .value
        ?.level(attempt.levelNumber);
    final MysteryBox? box = level?.box(attempt.boxId);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 58,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Challenge locked',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You left the app while solving Level '
                          '${attempt.levelNumber}'
                          '${box == null ? '' : ' · ${box.title}'}. '
                          'Your tile is still yours, but a teacher must enter '
                          'the PIN before you can code again.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                        if (box != null && box.brief.trim().isNotEmpty) ...[
                          const SizedBox(height: 18),
                          _ReadOnlyBrief(brief: box.brief, game: game),
                        ],
                        const SizedBox(height: 22),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: _buildStep(context, scheme),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context, ColorScheme scheme) {
    switch (_step) {
      case _LockStep.locked:
        return Column(
          key: const ValueKey<String>('locked'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FilledButton.icon(
              onPressed: _busy ? null : _showPinEntry,
              icon: const Icon(Icons.key_rounded),
              label: const Text('Unlock with teacher PIN'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _showGiveUpConfirmation,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Give up & choose another tile'),
            ),
            const SizedBox(height: 12),
            Text(
              'Giving up is free and needs no PIN. It counts as one of your '
              '$kMaxBoxesPerLevel give-ups in this level.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
            ),
          ],
        );

      case _LockStep.enterPin:
        return Column(
          key: const ValueKey<String>('pin'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _pinController,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              enabled: !_busy,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Six-digit teacher PIN',
                counterText: '',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _unlock(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _unlock,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.lock_open_rounded),
              label: const Text('Unlock & continue'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _busy ? null : _backToLocked,
              child: const Text('Back'),
            ),
          ],
        );

      case _LockStep.confirmGiveUp:
        return Column(
          key: const ValueKey<String>('confirm'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Give up this tile? You cannot reopen it, and it counts as one '
              'of your $kMaxBoxesPerLevel give-ups in this level.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: _busy ? null : _giveUp,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Yes, give up'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _busy ? null : _backToLocked,
              child: const Text('Keep this tile'),
            ),
          ],
        );
    }
  }
}

class _ReadOnlyBrief extends StatelessWidget {
  const _ReadOnlyBrief({required this.brief, required this.game});

  final String brief;
  final GameTheme game;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: game.mysteryGlow.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.flag_outlined, size: 18, color: game.mysteryGlow),
              const SizedBox(width: 8),
              Text('Your mission', style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(brief, style: theme.textTheme.bodySmall?.copyWith(height: 1.45)),
        ],
      ),
    );
  }
}
