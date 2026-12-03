import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../domain/box_progress.dart';
import '../domain/level_box_usage.dart';
import 'progress_providers.dart';

String _usageKey(String studentId) => 'box_usage_$studentId';

final StreamProvider<Map<int, LevelBoxUsage>> boxUsageProvider =
    StreamProvider<Map<int, LevelBoxUsage>>((Ref ref) {
      final StudentProfile? student = ref.watch(sessionProvider).value;
      if (student == null) {
        return Stream<Map<int, LevelBoxUsage>>.value(
          const <int, LevelBoxUsage>{},
        );
      }
      return ref
          .watch(settingsRepositoryProvider)
          .watch(_usageKey(student.id))
          .map(_decode);
    });

Map<int, LevelBoxUsage> _decode(String? raw) {
  if (raw == null || raw.isEmpty) {
    return const <int, LevelBoxUsage>{};
  }
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const <int, LevelBoxUsage>{};
    }
    final Map<int, LevelBoxUsage> result = <int, LevelBoxUsage>{};
    decoded.forEach((Object? key, Object? value) {
      final int? level = key is String ? int.tryParse(key) : null;
      if (level != null && value is Map) {
        result[level] = LevelBoxUsage.fromJson(
          level,
          value.cast<String, dynamic>(),
        );
      }
    });
    return result;
  } catch (_) {
    return const <int, LevelBoxUsage>{};
  }
}

final Provider<BoxUsageController> boxUsageControllerProvider =
    Provider<BoxUsageController>((Ref ref) => BoxUsageController(ref));

class BoxUsageController {
  BoxUsageController(this._ref);

  final Ref _ref;

  Future<LevelBoxUsage> _read(String studentId, int levelNumber) async {
    final String? raw = await _ref
        .read(settingsRepositoryProvider)
        .read(_usageKey(studentId));
    final Map<int, LevelBoxUsage> map = _decode(raw);
    return map[levelNumber] ?? LevelBoxUsage.empty(levelNumber);
  }

  Future<void> _write(String studentId, LevelBoxUsage usage) async {
    final String? raw = await _ref
        .read(settingsRepositoryProvider)
        .read(_usageKey(studentId));
    final Map<int, LevelBoxUsage> map = Map<int, LevelBoxUsage>.of(
      _decode(raw),
    );
    map[usage.levelNumber] = usage;

    final Map<String, dynamic> json = <String, dynamic>{
      for (final MapEntry<int, LevelBoxUsage> entry in map.entries)
        '${entry.key}': entry.value.toJson(),
    };
    await _ref
        .read(settingsRepositoryProvider)
        .write(_usageKey(studentId), jsonEncode(json));
  }

  Future<bool> markOpened({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    final LevelBoxUsage usage = await _read(studentId, levelNumber);
    if (usage.isOpened(boxId)) {
      return true;
    }
    if (usage.isAbandoned(boxId)) {
      return false;
    }

    if (await _lockedByGiveUps(studentId, levelNumber, usage)) {
      return false;
    }
    await _write(
      studentId,
      usage.copyWith(opened: <String>{...usage.opened, boxId}),
    );
    return true;
  }

  /// The level lock counts only give-ups on boxes that are still unsolved.
  Future<bool> _lockedByGiveUps(
    String studentId,
    int levelNumber,
    LevelBoxUsage usage,
  ) async {
    if (usage.abandoned.length < kMaxBoxesPerLevel) {
      return false;
    }
    int giveUps = 0;
    for (final String boxId in usage.abandoned) {
      final BoxProgress? progress = await _ref
          .read(progressRepositoryProvider)
          .find(studentId: studentId, levelNumber: levelNumber, boxId: boxId);
      if (!(progress?.completed ?? false)) {
        giveUps++;
      }
    }
    return giveUps >= kMaxBoxesPerLevel;
  }

  Future<void> markAbandoned({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    // A box that has already been cleared is not a give-up. Recording it would
    // push the level towards its give-up limit and lock boxes that should
    // still be playable.
    final BoxProgress? progress = await _ref
        .read(progressRepositoryProvider)
        .find(studentId: studentId, levelNumber: levelNumber, boxId: boxId);
    if (progress?.completed ?? false) {
      return;
    }
    final LevelBoxUsage usage = await _read(studentId, levelNumber);
    await _write(
      studentId,
      usage.copyWith(abandoned: <String>{...usage.abandoned, boxId}),
    );
  }

  Future<void> resetForStudent(String studentId) =>
      _ref.read(settingsRepositoryProvider).remove(_usageKey(studentId));

  Future<void> resetLevel({
    required String studentId,
    required int levelNumber,
  }) async {
    final String? raw = await _ref
        .read(settingsRepositoryProvider)
        .read(_usageKey(studentId));
    final Map<int, LevelBoxUsage> map = Map<int, LevelBoxUsage>.of(
      _decode(raw),
    );
    if (!map.containsKey(levelNumber)) {
      return;
    }
    map.remove(levelNumber);

    final Map<String, dynamic> json = <String, dynamic>{
      for (final MapEntry<int, LevelBoxUsage> entry in map.entries)
        '${entry.key}': entry.value.toJson(),
    };
    await _ref
        .read(settingsRepositoryProvider)
        .write(_usageKey(studentId), jsonEncode(json));
  }
}
