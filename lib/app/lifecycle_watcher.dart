import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../features/exam/application/exam_mode_controller.dart';
import '../features/profiles/domain/student_profile.dart';
import '../features/profiles/domain/student_repository.dart';
import '../features/progress/application/active_attempt_controller.dart';

class AppLifecycleWatcher extends ConsumerStatefulWidget {
  const AppLifecycleWatcher({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLifecycleWatcher> createState() =>
      _AppLifecycleWatcherState();
}

class _AppLifecycleWatcherState extends ConsumerState<AppLifecycleWatcher>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_lockEveryAttempt());
      unawaited(
        ref.read(examModeControllerProvider.notifier).recordInterruption(),
      );
    }
  }

  /// Locks every stored attempt, not only the selected profile. This keeps a
  /// profile switch from leaving another student's box unlocked across an app
  /// exit.
  Future<void> _lockEveryAttempt() async {
    final ActiveAttemptController attempts = ref.read(
      activeAttemptControllerProvider,
    );
    final StudentRepository students = ref.read(studentRepositoryProvider);
    try {
      final List<StudentProfile> all = await students.readAll();
      for (final StudentProfile student in all) {
        await attempts.lock(student.id);
      }
    } catch (_) {
      // Pausing must never crash the app if storage is briefly unavailable.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
