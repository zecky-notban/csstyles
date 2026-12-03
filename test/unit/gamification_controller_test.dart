import 'dart:convert';

import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/providers.dart';
import 'package:css_mystery_game/features/gamification/application/gamification_controller.dart';
import 'package:css_mystery_game/features/gamification/domain/gamification.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late ProviderContainer container;
  late GamificationController controller;

  const String studentId = 'stu_xp';

  setUp(() {
    database = AppDatabase.inMemory();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    controller = container.read(gamificationControllerProvider);
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  Future<GamificationState> state() async {
    final String? raw = await container
        .read(settingsRepositoryProvider)
        .read('gamification_$studentId');
    if (raw == null || raw.isEmpty) {
      return const GamificationState();
    }
    return GamificationState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> solve(int level, String box, {int boxesInLevel = 3}) async {
    await controller.openBox(
      studentId: studentId,
      levelNumber: level,
      boxId: box,
    );
    await controller.completeChallenge(
      studentId: studentId,
      levelNumber: level,
      boxId: box,
      levelBoxCount: boxesInLevel,
      elapsed: const Duration(minutes: 6),
    );
  }

  test('the first open pays 5 XP once in the whole game', () async {
    final XpUpdate? first = await controller.openBox(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'a',
    );
    expect(first, isNotNull);
    expect(first!.state.xp, Xp.openBox);

    final XpUpdate? reopening = await controller.openBox(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'a',
    );
    expect(reopening, isNull);

    final XpUpdate? secondTile = await controller.openBox(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'b',
    );
    expect(secondTile, isNotNull);
    expect(secondTile!.state.xp, Xp.openBox);
  });

  test('three tiles pay the example total of 25 XP', () async {
    await solve(1, 'a');
    await solve(1, 'b');
    await solve(1, 'c');

    final GamificationState result = await state();
    expect(result.xp, 25);
    expect(result.solvedTiles, hasLength(3));
  });

  test('the next three tiles pay 20 XP without another open reward', () async {
    for (final String box in <String>['a', 'b', 'c', 'd', 'e', 'f']) {
      await solve(1, box, boxesInLevel: 6);
    }

    final GamificationState result = await state();
    expect(result.xp, 45);
    expect(result.clearedLevels, contains('1'));
  });

  test('a solved tile never pays XP twice', () async {
    await solve(1, 'a');
    final int afterFirst = (await state()).xp;

    await controller.openBox(studentId: studentId, levelNumber: 1, boxId: 'a');
    final XpUpdate? repeat = await controller.completeChallenge(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'a',
      levelBoxCount: 3,
      elapsed: Duration.zero,
    );

    expect(repeat, isNull);
    expect((await state()).xp, afterFirst);
  });

  test('every clue costs 20 XP in every level and box', () async {
    await controller.grantXp(studentId: studentId, amount: 100);

    await controller.buyClue(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'a',
      property: 'color',
    );
    await controller.buyClue(
      studentId: studentId,
      levelNumber: 4,
      boxId: 'z',
      property: 'padding',
    );
    final XpUpdate? third = await controller.buyClue(
      studentId: studentId,
      levelNumber: 6,
      boxId: 'q',
      property: 'border-radius',
      valueClue: true,
    );

    expect(third, isNotNull);
    expect(third!.state.xp, 100 - Xp.clueCost * 3);
    expect(Xp.clueCost, 20);
  });

  test('clues cannot be bought without enough XP', () async {
    await controller.grantXp(studentId: studentId, amount: 19);

    final XpUpdate? update = await controller.buyClue(
      studentId: studentId,
      levelNumber: 1,
      boxId: 'a',
      property: 'color',
    );

    expect(update, isNull);
    expect((await state()).xp, 19);
  });

  test('solving three tiles marks a level cleared', () async {
    await solve(1, 'a', boxesInLevel: 6);
    await solve(1, 'b', boxesInLevel: 6);
    expect((await state()).clearedLevels, isEmpty);

    await solve(1, 'c', boxesInLevel: 6);
    expect((await state()).clearedLevels, contains('1'));
  });

  test(
    'solving three tiles of a level unlocks its badges without XP',
    () async {
      await solve(1, 'a');
      await solve(1, 'b');
      final GamificationState before = await state();
      expect(before.achievements, isNot(contains('level_clear')));

      await solve(1, 'c');
      final GamificationState after = await state();

      expect(after.xp, before.xp + Xp.correctTile + Xp.threeTileBonus);
      expect(after.achievements, contains('level_clear'));
      expect(after.achievements, contains('first_clear'));
      expect(after.achievements, contains('first_open'));
    },
  );

  test('badge progress is derived from what the student finished', () async {
    await solve(1, 'a');
    final GamificationState result = await state();

    expect(achievementProgress(result, 'tile_10'), 1);
    expect(achievementProgress(result, 'level_3'), 0);
    expect(achievementProgress(result, 'first_clue'), 0);

    final Achievement ten = kAchievements.firstWhere(
      (Achievement a) => a.id == 'tile_10',
    );
    expect(ten.target, 10);
    expect(ten.description, isNotEmpty);
  });
}
