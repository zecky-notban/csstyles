import 'package:css_mystery_game/data/providers.dart';
import 'package:css_mystery_game/features/exam/application/exam_mode_controller.dart';
import 'package:css_mystery_game/features/settings/domain/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySettings implements SettingsRepository {
  final Map<String, String> values = <String, String>{};

  @override
  Stream<String?> watch(String key) => Stream<String?>.value(values[key]);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  late _MemorySettings settings;
  late ProviderContainer container;

  setUp(() {
    settings = _MemorySettings();
    container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
    );
    addTearDown(container.dispose);
  });

  Future<ExamModeController> loadController() async {
    await container.read(examModeControllerProvider.future);
    return container.read(examModeControllerProvider.notifier);
  }

  ExamModeState state() => container.read(examModeControllerProvider).value!;

  test('ignores interruptions when exam mode is off', () async {
    final ExamModeController exam = await loadController();

    await exam.recordInterruption();

    expect(state().interruptions, 0);
    expect(state().hasActiveAttempt, isFalse);
  });

  test('ignores interruptions without an active attempt', () async {
    final ExamModeController exam = await loadController();
    await exam.setEnabled(true);

    await exam.recordInterruption();

    expect(state().interruptions, 0);
  });

  test('counts and persists interruptions for the active attempt', () async {
    final ExamModeController exam = await loadController();
    await exam.setEnabled(true);
    await exam.startAttempt(
      studentId: 'student-1',
      levelNumber: 2,
      boxId: 'box_2',
    );

    await exam.recordInterruption();
    await exam.recordInterruption();

    expect(state().hasActiveAttempt, isTrue);
    expect(state().interruptions, 2);
    expect(state().lastInterruptionAt, isNotNull);

    final List<ExamInterruption> log = await exam.interruptionLog();
    expect(log.length, 2);
    expect(log.last.boxId, 'box_2');
    expect(log.last.levelNumber, 2);
  });

  test('ending an attempt clears the counters', () async {
    final ExamModeController exam = await loadController();
    await exam.setEnabled(true);
    await exam.startAttempt(
      studentId: 'student-1',
      levelNumber: 1,
      boxId: 'box_1',
    );
    await exam.recordInterruption();

    await exam.endAttempt();

    expect(state().hasActiveAttempt, isFalse);
    expect(state().interruptions, 0);

    expect((await exam.interruptionLog()).length, 1);
  });

  test('exam mode is always on and cannot be disabled', () async {
    final ExamModeController exam = await loadController();
    await exam.startAttempt(
      studentId: 'student-1',
      levelNumber: 1,
      boxId: 'box_1',
    );

    await exam.setEnabled(false);

    expect(state().enabled, isTrue);
    expect(state().hasActiveAttempt, isTrue);

    await exam.recordInterruption();
    expect(state().interruptions, 1);
  });

  test('persists the exam mode flag for the next launch', () async {
    final ExamModeController exam = await loadController();
    await exam.setEnabled(true);

    final ProviderContainer second = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(settings)],
    );
    addTearDown(second.dispose);

    final ExamModeState restored = await second.read(
      examModeControllerProvider.future,
    );
    expect(restored.enabled, isTrue);
  });
}
