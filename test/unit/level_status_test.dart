import 'package:css_mystery_game/features/content/application/level_status.dart';
import 'package:css_mystery_game/features/content/domain/challenge_content.dart';
import 'package:css_mystery_game/features/progress/domain/box_progress.dart';
import 'package:flutter_test/flutter_test.dart';

MysteryBox _box(String id) {
  return MysteryBox(
    id: id,
    title: 'Box $id',
    teaser: 'Teaser',
    brief: 'Brief',
    instructions: const <SolveInstruction>[SolveInstruction.step('Step')],
    starterHtml: '<p>Hello</p>',
    starterCss: 'p { color: red; }',
    passingScore: 70,
    checks: const <StyleCheck>[
      StyleCheck(
        id: 'check',
        label: 'Check',
        selector: 'p',
        property: 'color',
        expected: 'rgb(255, 0, 0)',
        points: 100,
      ),
    ],
  );
}

ChallengeLevel _level(int number, List<String> boxIds) {
  return ChallengeLevel(
    number: number,
    title: 'Level $number',
    subtitle: 'Subtitle',
    passingScore: 70,
    boxes: boxIds.map(_box).toList(growable: false),
  );
}

ContentLibrary _library(List<ChallengeLevel> levels) {
  return ContentLibrary(levels: levels, issues: const <ContentIssue>[]);
}

BoxProgress _progress(int levelNumber, String boxId, {bool completed = true}) {
  return BoxProgress(
    studentId: 'stu_test',
    levelNumber: levelNumber,
    boxId: boxId,
    bestScore: completed ? 90 : 40,
    attemptCount: 1,
    completed: completed,
    completedAt: completed ? DateTime.utc(2026, 1, 1) : null,
    updatedAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  test('always reports six levels and unlocks level 1', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: const ContentLibrary.empty(),
      progress: const <BoxProgress>[],
    );

    expect(statuses, hasLength(6));
    expect(statuses.map((LevelStatus status) => status.number), <int>[
      1,
      2,
      3,
      4,
      5,
      6,
    ]);
    expect(statuses.first.isUnlocked, isTrue);
    expect(statuses.first.hasContent, isFalse);
    expect(statuses.first.canPlay, isFalse);
    expect(statuses[1].isUnlocked, isFalse);
    expect(statuses[1].lockReason, 'No challenge pack installed yet.');
  });

  test('level 1 with content is playable before any progress', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b', 'c']),
        _level(2, <String>['d', 'e']),
      ]),
      progress: const <BoxProgress>[],
    );

    expect(statuses.first.canPlay, isTrue);
    expect(statuses.first.totalBoxes, 3);
    expect(statuses.first.completedBoxes, 0);
    expect(statuses.first.completion, 0);

    expect(statuses[1].isUnlocked, isFalse);
    expect(statuses[1].lockReason, 'Solve 3 tiles in Level 1 to unlock.');
  });

  test('one solved tile does not unlock the next level', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b', 'c']),
        _level(2, <String>['d', 'e']),
      ]),
      progress: <BoxProgress>[_progress(1, 'b')],
    );

    expect(statuses[1].isUnlocked, isFalse);
    expect(statuses[1].canPlay, isFalse);
    expect(statuses[2].isUnlocked, isFalse);

    expect(statuses.first.completedBoxes, 1);
    expect(statuses.first.completion, closeTo(1 / 3, 0.0001));
    expect(statuses.first.isComplete, isFalse);
  });

  test('two solved tiles do not unlock the next level', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b', 'c', 'd', 'e', 'f']),
        _level(2, <String>['g', 'h']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a'), _progress(1, 'b')],
    );

    expect(statuses[1].isUnlocked, isFalse);
    expect(statuses[1].lockReason, 'Solve 3 tiles in Level 1 to unlock.');
  });

  test('solving three tiles unlocks the next level automatically', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b', 'c', 'd', 'e', 'f']),
        _level(2, <String>['g', 'h']),
        _level(3, <String>['i']),
      ]),
      progress: <BoxProgress>[
        _progress(1, 'a'),
        _progress(1, 'b'),
        _progress(1, 'c'),
      ],
    );

    expect(statuses.first.isComplete, isFalse);
    expect(statuses[1].isUnlocked, isTrue);
    expect(statuses[1].canPlay, isTrue);
    expect(statuses[2].isUnlocked, isFalse);
  });

  test('a level with fewer than three tiles needs all of them', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b']),
        _level(2, <String>['c']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a')],
    );

    expect(statuses[1].isUnlocked, isFalse);

    final List<LevelStatus> afterSecond = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b']),
        _level(2, <String>['c']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a'), _progress(1, 'b')],
    );

    expect(afterSecond[1].isUnlocked, isTrue);
  });

  test('completed levels stay accessible after later progress', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a']),
        _level(2, <String>['b']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a'), _progress(2, 'b')],
    );

    expect(statuses.first.canPlay, isTrue);
    expect(statuses[1].canPlay, isTrue);
  });

  test('a level is complete only when every box is cleared', () {
    final List<LevelStatus> complete = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a', 'b']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a'), _progress(1, 'b')],
    );

    expect(complete.first.isComplete, isTrue);
    expect(complete.first.completedBoxes, 2);
    expect(complete.first.completion, 1);
  });

  test('progress rows for removed boxes do not inflate completion', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a'), _progress(1, 'removed')],
    );

    expect(statuses.first.completedBoxes, 1);
    expect(statuses.first.isComplete, isTrue);
  });

  test('an incomplete attempt does not unlock the next level', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a']),
        _level(2, <String>['b']),
      ]),
      progress: <BoxProgress>[_progress(1, 'a', completed: false)],
    );

    expect(statuses[1].isUnlocked, isFalse);
    expect(statuses.first.completedBoxes, 0);
  });

  test('a missing middle level keeps later levels locked', () {
    final List<LevelStatus> statuses = buildLevelStatuses(
      library: _library(<ChallengeLevel>[
        _level(1, <String>['a']),
        _level(3, <String>['c']),
      ]),
      progress: const <BoxProgress>[],
    );

    expect(statuses[2].hasContent, isTrue);
    expect(statuses[2].isUnlocked, isFalse);
    expect(statuses[2].canPlay, isFalse);
  });
}
