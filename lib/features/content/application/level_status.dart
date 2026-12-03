import 'package:flutter/foundation.dart';

import '../../progress/domain/box_progress.dart';
import '../domain/challenge_content.dart';

@immutable
class LevelStatus {
  const LevelStatus({
    required this.number,
    required this.hasContent,
    required this.isUnlocked,
    required this.completedBoxes,
    required this.totalBoxes,
    this.level,
  });

  final int number;
  final bool hasContent;
  final bool isUnlocked;
  final int completedBoxes;
  final int totalBoxes;
  final ChallengeLevel? level;

  bool get isComplete =>
      hasContent && totalBoxes > 0 && completedBoxes == totalBoxes;

  bool get isCleared => hasContent && completedBoxes > 0;

  bool get canPlay => hasContent && isUnlocked;

  double get completion {
    if (!hasContent || totalBoxes == 0) {
      return 0;
    }
    return completedBoxes / totalBoxes;
  }

  String? get lockReason {
    if (!hasContent) {
      return 'No challenge pack installed yet.';
    }
    if (!isUnlocked) {
      return 'Solve $kTilesToUnlockNextLevel tiles in Level ${number - 1} '
          'to unlock.';
    }
    return null;
  }
}

/// How many tiles of a level must be solved before the next level opens.
const int kTilesToUnlockNextLevel = 3;

/// A level opens once [kTilesToUnlockNextLevel] tiles of the level before it
/// are solved (or all of its tiles, when the level holds fewer). Levels that
/// are already open stay open, because their progress does not disappear. The
/// bundled levels are installed in order, so a missing pack keeps the levels
/// after it locked.
bool isLevelUnlocked({
  required int levelNumber,
  required List<BoxProgress> progress,
  required ContentLibrary library,
}) {
  if (levelNumber <= 1) {
    return true;
  }
  final ChallengeLevel? previous = library.level(levelNumber - 1);
  if (previous == null || previous.boxes.isEmpty) {
    return false;
  }
  final Set<String> solved = <String>{
    for (final BoxProgress entry in progress)
      if (entry.completed && entry.levelNumber == levelNumber - 1) entry.boxId,
  };
  final int solvedCount = previous.boxes
      .where((MysteryBox box) => solved.contains(box.id))
      .length;
  final int goal = previous.boxes.length < kTilesToUnlockNextLevel
      ? previous.boxes.length
      : kTilesToUnlockNextLevel;
  return solvedCount >= goal;
}

List<LevelStatus> buildLevelStatuses({
  required ContentLibrary library,
  required List<BoxProgress> progress,
}) {
  final Set<String> completedKeys = <String>{
    for (final BoxProgress entry in progress)
      if (entry.completed) _key(entry.levelNumber, entry.boxId),
  };

  final List<LevelStatus> statuses = <LevelStatus>[];
  for (int number = 1; number <= 6; number++) {
    final ChallengeLevel? level = library.level(number);
    final int completedBoxes = level == null
        ? 0
        : level.boxes
              .where(
                (MysteryBox box) =>
                    completedKeys.contains(_key(number, box.id)),
              )
              .length;

    final bool unlocked = isLevelUnlocked(
      levelNumber: number,
      progress: progress,
      library: library,
    );

    statuses.add(
      LevelStatus(
        number: number,
        hasContent: level != null,
        isUnlocked: unlocked,
        completedBoxes: completedBoxes,
        totalBoxes: level?.boxes.length ?? 0,
        level: level,
      ),
    );
  }
  return statuses;
}

String _key(int levelNumber, String boxId) => '$levelNumber:$boxId';
