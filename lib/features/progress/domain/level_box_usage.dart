import 'package:flutter/foundation.dart';

@immutable
class LevelBoxUsage {
  const LevelBoxUsage({
    required this.levelNumber,
    required this.opened,
    required this.abandoned,
  });

  const LevelBoxUsage.empty(this.levelNumber)
    : opened = const <String>{},
      abandoned = const <String>{};

  final int levelNumber;

  final Set<String> opened;

  final Set<String> abandoned;

  int get giveUps => abandoned.length;

  bool get isLocked => abandoned.length >= kMaxBoxesPerLevel;

  bool isOpened(String boxId) => opened.contains(boxId);

  bool isAbandoned(String boxId) => abandoned.contains(boxId);

  bool isInProgress(String boxId) => isOpened(boxId) && !isAbandoned(boxId);

  /// Returns this usage with solved boxes removed from both sets.
  ///
  /// A box that was cleared can never count as a give-up, so it must not
  /// push the level towards its give-up limit.
  LevelBoxUsage withoutCompleted(Set<String> completedBoxIds) {
    if (completedBoxIds.isEmpty ||
        (!abandoned.any(completedBoxIds.contains) &&
            !opened.any(completedBoxIds.contains))) {
      return this;
    }
    return LevelBoxUsage(
      levelNumber: levelNumber,
      opened: opened.difference(completedBoxIds),
      abandoned: abandoned.difference(completedBoxIds),
    );
  }

  LevelBoxUsage copyWith({Set<String>? opened, Set<String>? abandoned}) {
    return LevelBoxUsage(
      levelNumber: levelNumber,
      opened: opened ?? this.opened,
      abandoned: abandoned ?? this.abandoned,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'opened': opened.toList(growable: false),
      'abandoned': abandoned.toList(growable: false),
    };
  }

  factory LevelBoxUsage.fromJson(int levelNumber, Map<String, dynamic> json) {
    Set<String> readSet(String key) {
      final Object? raw = json[key];
      if (raw is! List) {
        return const <String>{};
      }
      return <String>{
        for (final Object? entry in raw)
          if (entry is String && entry.isNotEmpty) entry,
      };
    }

    return LevelBoxUsage(
      levelNumber: levelNumber,
      opened: readSet('opened'),
      abandoned: readSet('abandoned'),
    );
  }
}

const int kMaxBoxesPerLevel = 3;
