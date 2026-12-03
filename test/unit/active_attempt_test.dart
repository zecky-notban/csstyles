import 'dart:convert';

import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/providers.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/features/progress/application/active_attempt_controller.dart';
import 'package:css_mystery_game/features/progress/domain/active_attempt.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const String _studentId = 'student-1';

ProviderContainer _container(AppDatabase database, String bootId) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(database),
      appBootIdProvider.overrideWithValue(bootId),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('an active attempt survives a JSON round-trip', () {
    final ActiveAttempt attempt = ActiveAttempt(
      levelNumber: 2,
      boxId: 'mbox3',
      startedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      locked: true,
      bootId: 'boot-a',
    );

    final ActiveAttempt copy =
        ActiveAttempt.decode(attempt.encode()) ?? attempt;

    expect(copy, attempt);
  });

  test('an attempt from an earlier app run is always locked', () {
    final ActiveAttempt attempt = ActiveAttempt(
      levelNumber: 1,
      boxId: 'mbox1',
      startedAt: DateTime.utc(2026, 1, 1),
      locked: false,
      bootId: 'boot-a',
    );

    expect(attempt.normalizedForBoot('boot-a').locked, isFalse);
    expect(attempt.normalizedForBoot('boot-b').locked, isTrue);
  });

  test('a missing boot id is treated as an earlier run', () {
    final ActiveAttempt? attempt = ActiveAttempt.decode(
      jsonEncode(<String, Object?>{
        'level': 1,
        'boxId': 'mbox1',
        'startedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
        'locked': false,
      }),
    );

    expect(attempt, isNotNull);
    expect(attempt!.normalizedForBoot('boot-current').locked, isTrue);
  });

  test('malformed JSON does not create an attempt', () {
    expect(ActiveAttempt.decode('not json'), isNull);
    expect(ActiveAttempt.decode('{"level": 1}'), isNull);
    expect(ActiveAttempt.decode('{"level": 0, "boxId": "x"}'), isNull);
  });

  test(
    'start creates an unlocked attempt and preserves the same box',
    () async {
      final AppDatabase database = AppDatabase.inMemory();
      addTearDown(database.close);
      final ProviderContainer container = _container(database, 'boot-a');
      final ActiveAttemptController controller = container.read(
        activeAttemptControllerProvider,
      );

      final ActiveAttempt? first = await controller.start(
        studentId: _studentId,
        levelNumber: 1,
        boxId: 'mbox1',
      );

      expect(first, isNotNull);
      expect(first!.locked, isFalse);
      expect(first.bootId, 'boot-a');
      expect(first.levelNumber, 1);
      expect(first.boxId, 'mbox1');

      final ActiveAttempt? same = await controller.start(
        studentId: _studentId,
        levelNumber: 1,
        boxId: 'mbox1',
      );
      expect(same!.startedAt, first.startedAt);

      final ActiveAttempt? other = await controller.start(
        studentId: _studentId,
        levelNumber: 1,
        boxId: 'mbox2',
      );
      expect(other, isNull);
    },
  );

  test('lock and unlock keep the original start time', () async {
    final AppDatabase database = AppDatabase.inMemory();
    addTearDown(database.close);
    final ProviderContainer container = _container(database, 'boot-a');
    final ActiveAttemptController controller = container.read(
      activeAttemptControllerProvider,
    );

    final ActiveAttempt started = (await controller.start(
      studentId: _studentId,
      levelNumber: 1,
      boxId: 'mbox1',
    ))!;

    await controller.lock(_studentId);
    final ActiveAttempt locked = (await controller.read(_studentId))!;
    expect(locked.locked, isTrue);
    expect(locked.startedAt, started.startedAt);

    expect(
      await controller.start(
        studentId: _studentId,
        levelNumber: 1,
        boxId: 'mbox1',
      ),
      isNull,
    );

    await controller.unlock(_studentId);
    final ActiveAttempt unlocked = (await controller.read(_studentId))!;
    expect(unlocked.locked, isFalse);
    expect(unlocked.startedAt, started.startedAt);
  });

  test('an earlier run is locked when read during a new run', () async {
    final AppDatabase database = AppDatabase.inMemory();
    addTearDown(database.close);

    final ProviderContainer firstRun = _container(database, 'boot-a');
    await firstRun
        .read(activeAttemptControllerProvider)
        .start(studentId: _studentId, levelNumber: 1, boxId: 'mbox1');

    final ProviderContainer secondRun = _container(database, 'boot-b');
    final ActiveAttempt? restored = await secondRun
        .read(activeAttemptControllerProvider)
        .read(_studentId);

    expect(restored, isNotNull);
    expect(restored!.locked, isTrue);
  });

  test('unlock during a new run allows coding again', () async {
    final AppDatabase database = AppDatabase.inMemory();
    addTearDown(database.close);

    final ProviderContainer firstRun = _container(database, 'boot-a');
    await firstRun
        .read(activeAttemptControllerProvider)
        .start(studentId: _studentId, levelNumber: 1, boxId: 'mbox1');

    final ProviderContainer secondRun = _container(database, 'boot-b');
    final ActiveAttemptController controller = secondRun.read(
      activeAttemptControllerProvider,
    );
    await controller.unlock(_studentId);

    final ActiveAttempt? unlocked = await controller.read(_studentId);
    expect(unlocked!.locked, isFalse);
    expect(unlocked.bootId, 'boot-b');
  });

  test('clear and resetForStudent remove the attempt', () async {
    final AppDatabase database = AppDatabase.inMemory();
    addTearDown(database.close);
    final ProviderContainer container = _container(database, 'boot-a');
    final ActiveAttemptController controller = container.read(
      activeAttemptControllerProvider,
    );

    await controller.start(
      studentId: _studentId,
      levelNumber: 1,
      boxId: 'mbox1',
    );
    await controller.clear(_studentId);
    expect(await controller.read(_studentId), isNull);

    await controller.start(
      studentId: _studentId,
      levelNumber: 2,
      boxId: 'mbox2',
    );
    await controller.resetForStudent(_studentId);
    expect(await controller.read(_studentId), isNull);
  });

  test('the attempt is stored under the per-student settings key', () async {
    final AppDatabase database = AppDatabase.inMemory();
    addTearDown(database.close);
    final ProviderContainer container = _container(database, 'boot-a');

    await container
        .read(activeAttemptControllerProvider)
        .start(studentId: _studentId, levelNumber: 1, boxId: 'mbox1');

    final String? raw = await DriftSettingsRepository(database)
        .read(activeAttemptKey(_studentId));
    expect(raw, isNotNull);
    expect(ActiveAttempt.decode(raw)?.boxId, 'mbox1');
  });
}
