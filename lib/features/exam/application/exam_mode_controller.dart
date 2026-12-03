import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../services/lifecycle_service.dart';
import '../../settings/domain/settings_repository.dart';

class ExamInterruption {
  const ExamInterruption({
    required this.studentId,
    required this.levelNumber,
    required this.boxId,
    required this.at,
  });

  final String studentId;
  final int levelNumber;
  final String boxId;
  final DateTime at;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'studentId': studentId,
      'levelNumber': levelNumber,
      'boxId': boxId,
      'at': at.toIso8601String(),
    };
  }

  factory ExamInterruption.fromJson(Map<String, dynamic> json) {
    return ExamInterruption(
      studentId: json['studentId'] as String? ?? '',
      levelNumber: json['levelNumber'] as int? ?? 1,
      boxId: json['boxId'] as String? ?? '',
      at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class ExamModeState {
  const ExamModeState({
    this.enabled = false,
    this.studentId,
    this.levelNumber,
    this.boxId,
    this.attemptId,
    this.interruptions = 0,
    this.lastInterruptionAt,
  });

  final bool enabled;
  final String? studentId;
  final int? levelNumber;
  final String? boxId;
  final String? attemptId;
  final int interruptions;
  final DateTime? lastInterruptionAt;

  bool get hasActiveAttempt =>
      attemptId != null && levelNumber != null && boxId != null;

  ExamModeState copyWith({
    bool? enabled,
    String? studentId,
    int? levelNumber,
    String? boxId,
    String? attemptId,
    int? interruptions,
    DateTime? lastInterruptionAt,
    bool clearAttempt = false,
    bool clearLastInterruption = false,
  }) {
    return ExamModeState(
      enabled: enabled ?? this.enabled,
      studentId: clearAttempt ? null : studentId ?? this.studentId,
      levelNumber: clearAttempt ? null : levelNumber ?? this.levelNumber,
      boxId: clearAttempt ? null : boxId ?? this.boxId,
      attemptId: clearAttempt ? null : attemptId ?? this.attemptId,
      interruptions: clearAttempt ? 0 : interruptions ?? this.interruptions,
      lastInterruptionAt: clearAttempt || clearLastInterruption
          ? null
          : lastInterruptionAt ?? this.lastInterruptionAt,
    );
  }
}

final AsyncNotifierProvider<ExamModeController, ExamModeState>
examModeControllerProvider =
    AsyncNotifierProvider<ExamModeController, ExamModeState>(
      ExamModeController.new,
    );

class ExamModeController extends AsyncNotifier<ExamModeState> {
  static const String enabledKey = 'exam_mode_enabled';
  static const String interruptionsKey = 'exam_interruptions';
  static const int _maxStoredInterruptions = 200;

  SettingsRepository get _settings => ref.read(settingsRepositoryProvider);

  @override
  Future<ExamModeState> build() async {
    return const ExamModeState(enabled: true);
  }

  Future<void> setEnabled(bool enabled) async {
    state = AsyncData(state.value ?? const ExamModeState(enabled: true));
    await _settings.write(enabledKey, 'true');
  }

  Future<void> startAttempt({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    final ExamModeState current = state.value ?? const ExamModeState();
    if (!current.enabled) {
      return;
    }
    final String attemptId = 'attempt_${DateTime.now().microsecondsSinceEpoch}';
    state = AsyncData(
      current.copyWith(
        studentId: studentId,
        levelNumber: levelNumber,
        boxId: boxId,
        attemptId: attemptId,
        interruptions: 0,
        clearLastInterruption: true,
      ),
    );
    ExamLifecycle.recordChallengeEntered(
      attemptId: attemptId,
      challengeId: boxId,
      boxId: boxId,
    );
  }

  Future<void> recordInterruption() async {
    final ExamModeState? current = state.value;
    if (current == null || !current.enabled || !current.hasActiveAttempt) {
      return;
    }

    final DateTime at = DateTime.now();
    state = AsyncData(
      current.copyWith(
        interruptions: current.interruptions + 1,
        lastInterruptionAt: at,
      ),
    );

    await _appendInterruption(
      ExamInterruption(
        studentId: current.studentId ?? '',
        levelNumber: current.levelNumber!,
        boxId: current.boxId!,
        at: at,
      ),
    );

    ExamLifecycle.recordInterruption(
      attemptId: current.attemptId ?? 'local',
      challengeId: current.boxId!,
      boxId: current.boxId!,
      timestamp: at,
    );
  }

  Future<void> endAttempt() async {
    final ExamModeState? current = state.value;
    if (current == null) {
      return;
    }
    _recordExit(current);
    state = AsyncData(current.copyWith(clearAttempt: true));
  }

  Future<List<ExamInterruption>> interruptionLog() async {
    final String? raw = await _settings.read(interruptionsKey);
    if (raw == null || raw.isEmpty) {
      return const <ExamInterruption>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <ExamInterruption>[];
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ExamInterruption.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <ExamInterruption>[];
    }
  }

  Future<void> clearInterruptionLog() => _settings.remove(interruptionsKey);

  Future<void> forgetStudent(String studentId) async {
    final List<ExamInterruption> log = await interruptionLog();
    final List<ExamInterruption> kept = log
        .where((ExamInterruption entry) => entry.studentId != studentId)
        .toList(growable: false);
    if (kept.length == log.length) {
      return;
    }
    if (kept.isEmpty) {
      await _settings.remove(interruptionsKey);
      return;
    }
    await _settings.write(
      interruptionsKey,
      jsonEncode(kept.map((ExamInterruption entry) => entry.toJson()).toList()),
    );
  }

  void _recordExit(ExamModeState current) {
    if (!current.hasActiveAttempt) {
      return;
    }
    ExamLifecycle.recordChallengeExited(
      attemptId: current.attemptId ?? 'local',
      challengeId: current.boxId!,
      boxId: current.boxId!,
      wasInterrupted: current.interruptions > 0,
    );
  }

  Future<void> _appendInterruption(ExamInterruption interruption) async {
    final List<ExamInterruption> log = <ExamInterruption>[
      ...await interruptionLog(),
      interruption,
    ];
    final List<ExamInterruption> trimmed = log.length > _maxStoredInterruptions
        ? log.sublist(log.length - _maxStoredInterruptions)
        : log;
    await _settings.write(
      interruptionsKey,
      jsonEncode(
        trimmed
            .map((ExamInterruption entry) => entry.toJson())
            .toList(growable: false),
      ),
    );
  }
}
