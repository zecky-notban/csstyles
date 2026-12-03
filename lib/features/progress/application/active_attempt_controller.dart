import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../domain/active_attempt.dart';
import '../domain/box_progress.dart';
import 'progress_providers.dart';

String activeAttemptKey(String studentId) => 'active_attempt_$studentId';

/// Identifies this run of the app. An attempt written by an earlier run is
/// always locked, which closes the "kill the app before it pauses" loophole.
final Provider<String> appBootIdProvider = Provider<String>((Ref ref) {
  return 'boot_${DateTime.now().microsecondsSinceEpoch}';
});

final StreamProvider<ActiveAttempt?> activeAttemptProvider =
    StreamProvider<ActiveAttempt?>((Ref ref) {
      final StudentProfile? student = ref.watch(sessionProvider).value;
      if (student == null) {
        return Stream<ActiveAttempt?>.value(null);
      }
      final String bootId = ref.watch(appBootIdProvider);
      return ref
          .watch(settingsRepositoryProvider)
          .watch(activeAttemptKey(student.id))
          .map(
            (String? raw) =>
                ActiveAttempt.decode(raw)?.normalizedForBoot(bootId),
          );
    });

/// Clears an attempt that was left behind on a tile which is already cleared.
///
/// Such a ghost attempt is ignored by the lock overlay and by the tile field,
/// but it must not stay in storage either: it is not a real attempt and it
/// could block the tiles of another level.
final FutureProvider<void> staleAttemptCleanupProvider = FutureProvider<void>((
  Ref ref,
) async {
  final StudentProfile? student = ref.watch(sessionProvider).value;
  final ActiveAttempt? attempt = ref.watch(activeAttemptProvider).value;
  if (student == null || attempt == null) {
    return;
  }
  final BoxProgress? progress = await ref
      .read(progressRepositoryProvider)
      .find(
        studentId: student.id,
        levelNumber: attempt.levelNumber,
        boxId: attempt.boxId,
      );
  if (progress?.completed ?? false) {
    await ref.read(activeAttemptControllerProvider).clear(student.id);
  }
});

final Provider<ActiveAttemptController> activeAttemptControllerProvider =
    Provider<ActiveAttemptController>(
      (Ref ref) => ActiveAttemptController(ref),
    );

class ActiveAttemptController {
  ActiveAttemptController(this._ref);

  final Ref _ref;

  String get _bootId => _ref.read(appBootIdProvider);

  Future<ActiveAttempt?> read(String studentId) async {
    final String? raw = await _ref
        .read(settingsRepositoryProvider)
        .read(activeAttemptKey(studentId));
    return ActiveAttempt.decode(raw)?.normalizedForBoot(_bootId);
  }

  Future<void> _write(String studentId, ActiveAttempt attempt) {
    return _ref
        .read(settingsRepositoryProvider)
        .write(activeAttemptKey(studentId), attempt.encode());
  }

  /// Starts an attempt for [boxId], or resumes the same one.
  ///
  /// Returns the active attempt, or null when another box is already active.
  /// A locked attempt is never replaced: the student must unlock or give up
  /// first.
  Future<ActiveAttempt?> start({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    final ActiveAttempt? existing = await read(studentId);
    if (existing != null) {
      if (existing.levelNumber == levelNumber && existing.boxId == boxId) {
        return existing.locked ? null : existing;
      }
      return null;
    }

    final ActiveAttempt attempt = ActiveAttempt(
      levelNumber: levelNumber,
      boxId: boxId,
      startedAt: DateTime.now(),
      locked: false,
      bootId: _bootId,
    );
    await _write(studentId, attempt);
    return attempt;
  }

  /// Locks an in-progress attempt without ending it.
  Future<void> lock(String studentId) async {
    final ActiveAttempt? existing = await read(studentId);
    if (existing == null || existing.locked) {
      return;
    }
    await _write(studentId, existing.copyWith(locked: true));
  }

  /// Clears the lock and lets the student continue with the same attempt.
  Future<void> unlock(String studentId) async {
    final ActiveAttempt? existing = await read(studentId);
    if (existing == null) {
      return;
    }
    await _write(studentId, existing.copyWith(locked: false, bootId: _bootId));
  }

  Future<void> clear(String studentId) =>
      _ref.read(settingsRepositoryProvider).remove(activeAttemptKey(studentId));

  Future<void> resetForStudent(String studentId) => clear(studentId);
}
