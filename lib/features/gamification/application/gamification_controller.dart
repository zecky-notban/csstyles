import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../content/application/level_status.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';
import '../domain/gamification.dart';

String _gamificationKey(String studentId) => 'gamification_$studentId';

String _clueKey(int level, String boxId, String property) =>
    '$level:$boxId:${property.trim().toLowerCase()}';

class GamificationState {
  const GamificationState({
    this.xp = 0,
    this.achievements = const <String>{},
    this.cluesBought = const <String>{},
    this.clueProperties = const <String>{},
    this.clueValues = const <String>{},
    this.openedTiles = const <String>{},
    this.solvedTiles = const <String>{},
    this.firstOpenRewarded = false,
    this.clearedLevels = const <String>{},
    this.fastClears = 0,
    this.clearsWithoutClue = 0,
    this.hexClears = 0,
    this.introSeen = false,
    this.resetUsed = false,
  });

  final int xp;
  final Set<String> achievements;

  final Set<String> cluesBought;

  /// Purchased clue scaffolds keyed `level:box:property`.
  final Set<String> clueProperties;

  /// Properties whose example value clue was bought, same key shape.
  final Set<String> clueValues;

  /// Tiles that have been opened at least once, keyed `level:box`.
  final Set<String> openedTiles;

  /// Tiles solved for the first time, keyed `level:box`. A key is added once,
  /// so revisiting a cleared tile can never pay XP a second time.
  final Set<String> solvedTiles;

  /// The one-time reward for opening the very first tile of the game.
  final bool firstOpenRewarded;

  final Set<String> clearedLevels;

  final int fastClears;

  final int clearsWithoutClue;

  /// Challenges completed using hex colors.
  final int hexClears;

  /// Whether the student has seen the HTML/CSS introduction.
  final bool introSeen;

  final bool resetUsed;

  bool hasBoughtClue(int level, String boxId) =>
      cluesBought.contains('$level:$boxId');

  bool hasClueProperty(int level, String boxId, String property) =>
      clueProperties.contains(_clueKey(level, boxId, property));

  bool hasClueValue(int level, String boxId, String property) =>
      clueValues.contains(_clueKey(level, boxId, property));

  Set<String> cluePropertiesFor(int level, String boxId) => <String>{
    for (final String key in clueProperties)
      if (key.startsWith('$level:$boxId:'))
        key.substring('$level:$boxId:'.length),
  };

  Set<String> clueValuesFor(int level, String boxId) => <String>{
    for (final String key in clueValues)
      if (key.startsWith('$level:$boxId:'))
        key.substring('$level:$boxId:'.length),
  };

  bool hasSolved(int level, String boxId) =>
      solvedTiles.contains('$level:$boxId');

  List<Achievement> get unlocked =>
      kAchievements.where((a) => achievements.contains(a.id)).toList();

  GamificationState copyWith({
    int? xp,
    Set<String>? achievements,
    Set<String>? cluesBought,
    Set<String>? clueProperties,
    Set<String>? clueValues,
    Set<String>? openedTiles,
    Set<String>? solvedTiles,
    bool? firstOpenRewarded,
    Set<String>? clearedLevels,
    int? fastClears,
    int? clearsWithoutClue,
    int? hexClears,
    bool? introSeen,
    bool? resetUsed,
  }) {
    return GamificationState(
      xp: xp ?? this.xp,
      achievements: achievements ?? this.achievements,
      cluesBought: cluesBought ?? this.cluesBought,
      clueProperties: clueProperties ?? this.clueProperties,
      clueValues: clueValues ?? this.clueValues,
      openedTiles: openedTiles ?? this.openedTiles,
      solvedTiles: solvedTiles ?? this.solvedTiles,
      firstOpenRewarded: firstOpenRewarded ?? this.firstOpenRewarded,
      clearedLevels: clearedLevels ?? this.clearedLevels,
      fastClears: fastClears ?? this.fastClears,
      clearsWithoutClue: clearsWithoutClue ?? this.clearsWithoutClue,
      hexClears: hexClears ?? this.hexClears,
      introSeen: introSeen ?? this.introSeen,
      resetUsed: resetUsed ?? this.resetUsed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'xp': xp,
    'achievements': achievements.toList(growable: false),
    'cluesBought': cluesBought.toList(growable: false),
    'clueProperties': clueProperties.toList(growable: false),
    'clueValues': clueValues.toList(growable: false),
    'openedTiles': openedTiles.toList(growable: false),
    'solvedTiles': solvedTiles.toList(growable: false),
    'firstOpenRewarded': firstOpenRewarded,
    'clearedLevels': clearedLevels.toList(growable: false),
    'fastClears': fastClears,
    'clearsWithoutClue': clearsWithoutClue,
    'hexClears': hexClears,
    'introSeen': introSeen,
    'resetUsed': resetUsed,
  };

  factory GamificationState.fromJson(Map<String, dynamic> json) {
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

    int readInt(String key) {
      final Object? value = json[key];
      if (value is! int) {
        return 0;
      }
      return value < 0 ? 0 : value;
    }

    // Older saves tracked the same facts under reward-specific keys. Fold them
    // into the new sets so a save from before this update can never pay XP for
    // a tile that was already cleared.
    final Set<String> openedTiles = <String>{
      ...readSet('openedTiles'),
      ...readSet('openedRewarded'),
    };
    final Set<String> solvedTiles = <String>{
      ...readSet('solvedTiles'),
      ...readSet('completedRewarded'),
      ...readSet('cssRewarded'),
    };

    return GamificationState(
      xp: readInt('xp'),
      achievements: readSet('achievements'),
      cluesBought: readSet('cluesBought'),
      clueProperties: readSet('clueProperties'),
      clueValues: readSet('clueValues'),
      openedTiles: openedTiles,
      solvedTiles: solvedTiles,
      firstOpenRewarded:
          json['firstOpenRewarded'] == true ||
          openedTiles.isNotEmpty ||
          solvedTiles.isNotEmpty,
      clearedLevels: readSet('clearedLevels'),
      fastClears: readInt('fastClears'),
      clearsWithoutClue: readInt('clearsWithoutClue'),
      hexClears: readInt('hexClears'),
      introSeen: json['introSeen'] == true,
      resetUsed: json['resetUsed'] == true,
    );
  }
}

/// How far a student has come on one badge. Capped by
/// [Achievement.target] when shown.
int achievementProgress(GamificationState state, String id) => switch (id) {
  'first_open' => state.openedTiles.isEmpty ? 0 : 1,
  'first_clear' => state.solvedTiles.isEmpty ? 0 : 1,
  'tile_10' || 'tile_20' => state.solvedTiles.length,
  'level_clear' || 'level_3' || 'level_6' => state.clearedLevels.length,
  'first_clue' || 'clue_5' => state.cluesBought.length,
  'speedy' => state.fastClears,
  'no_hints' => state.clearsWithoutClue,
  'hex_master' => state.hexClears,
  'flawless' => state.resetUsed ? 0 : state.clearedLevels.length,
  _ => 0,
};

class XpUpdate {
  const XpUpdate({
    required this.state,
    this.newAchievements = const <Achievement>[],
  });

  final GamificationState state;
  final List<Achievement> newAchievements;
}

final StreamProvider<GamificationState> gamificationProvider =
    StreamProvider<GamificationState>((Ref ref) {
      final StudentProfile? student = ref.watch(sessionProvider).value;
      if (student == null) {
        return Stream<GamificationState>.value(const GamificationState());
      }
      return ref
          .watch(settingsRepositoryProvider)
          .watch(_gamificationKey(student.id))
          .map(_decode);
    });

GamificationState _decode(String? raw) {
  if (raw == null || raw.isEmpty) {
    return const GamificationState();
  }
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const GamificationState();
    }
    return GamificationState.fromJson(decoded.cast<String, dynamic>());
  } catch (_) {
    return const GamificationState();
  }
}

final Provider<GamificationController> gamificationControllerProvider =
    Provider<GamificationController>((Ref ref) => GamificationController(ref));

class GamificationController {
  GamificationController(this._ref);

  final Ref _ref;

  static int _clampXp(int value) => value < 0 ? 0 : value;

  Future<GamificationState> _read(String studentId) async {
    final String? raw = await _ref
        .read(settingsRepositoryProvider)
        .read(_gamificationKey(studentId));
    return _decode(raw);
  }

  Future<void> _write(String studentId, GamificationState state) {
    return _ref
        .read(settingsRepositoryProvider)
        .write(_gamificationKey(studentId), jsonEncode(state.toJson()));
  }

  /// Saves [state] and awards every badge whose requirement it now meets.
  Future<XpUpdate> _finalize(
    String studentId,
    GamificationState state,
    Set<String> previousAchievements,
  ) async {
    final Set<String> unlocked = <String>{...state.achievements};
    for (final Achievement achievement in kAchievements) {
      if (achievementProgress(state, achievement.id) >= achievement.target) {
        unlocked.add(achievement.id);
      }
    }

    final List<Achievement> newly = kAchievements
        .where(
          (Achievement a) =>
              unlocked.contains(a.id) && !previousAchievements.contains(a.id),
        )
        .toList(growable: false);

    final GamificationState next = state.copyWith(achievements: unlocked);
    await _write(studentId, next);
    return XpUpdate(state: next, newAchievements: newly);
  }

  Future<void> markIntroSeen({required String studentId}) async {
    final GamificationState state = await _read(studentId);
    if (state.introSeen) {
      return;
    }
    await _write(studentId, state.copyWith(introSeen: true));
  }

  /// Records the first open of a tile.
  ///
  /// The +5 XP is paid once in the whole game; later tiles still count for the
  /// "First Tile" badge but pay nothing.
  Future<XpUpdate?> openBox({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    final GamificationState state = await _read(studentId);
    final String key = '$levelNumber:$boxId';
    if (state.openedTiles.contains(key)) {
      return null;
    }
    final bool firstOpen = !state.firstOpenRewarded;
    final GamificationState next = state.copyWith(
      xp: _clampXp(state.xp + (firstOpen ? Xp.openBox : 0)),
      openedTiles: <String>{...state.openedTiles, key},
      firstOpenRewarded: true,
    );
    return _finalize(studentId, next, state.achievements);
  }

  /// Buys one clue for a flat [Xp.clueCost]. Returns null when the clue is
  /// already owned, the property is empty, or the student cannot afford it.
  Future<XpUpdate?> buyClue({
    required String studentId,
    required int levelNumber,
    required String boxId,
    required String property,
    bool valueClue = false,
  }) async {
    final GamificationState state = await _read(studentId);
    final String normalized = property.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }
    if (valueClue
        ? state.hasClueValue(levelNumber, boxId, normalized)
        : state.hasClueProperty(levelNumber, boxId, normalized)) {
      return null;
    }
    if (state.xp < Xp.clueCost) {
      return null;
    }
    final Set<String> clues = <String>{
      ...state.cluesBought,
      '$levelNumber:$boxId',
    };
    final Set<String> clueProperties = valueClue
        ? state.clueProperties
        : <String>{
            ...state.clueProperties,
            _clueKey(levelNumber, boxId, normalized),
          };
    final Set<String> clueValues = valueClue
        ? <String>{
            ...state.clueValues,
            _clueKey(levelNumber, boxId, normalized),
          }
        : state.clueValues;
    final GamificationState next = state.copyWith(
      xp: _clampXp(state.xp - Xp.clueCost),
      cluesBought: clues,
      clueProperties: clueProperties,
      clueValues: clueValues,
    );
    return _finalize(studentId, next, state.achievements);
  }

  /// Pays for a tile's first successful solve.
  ///
  /// XP is `5` for the tile plus `5` for every new group of three solved
  /// tiles. [levelBoxCount] caps the goal for a level with fewer tiles than
  /// [kTilesToUnlockNextLevel]; reaching that goal marks the level as cleared.
  Future<XpUpdate?> completeChallenge({
    required String studentId,
    required int levelNumber,
    required String boxId,
    required int levelBoxCount,
    required Duration elapsed,
    bool usedHex = false,
  }) async {
    final GamificationState state = await _read(studentId);
    final String key = '$levelNumber:$boxId';
    if (state.solvedTiles.contains(key)) {
      return null;
    }

    final Set<String> solved = <String>{...state.solvedTiles, key};
    final int levelSolved = solved
        .where((String entry) => entry.startsWith('$levelNumber:'))
        .length;
    final Set<String> levels = <String>{...state.clearedLevels};
    final int unlockGoal = levelBoxCount < kTilesToUnlockNextLevel
        ? levelBoxCount
        : kTilesToUnlockNextLevel;
    if (unlockGoal > 0 && levelSolved >= unlockGoal) {
      levels.add('$levelNumber');
    }

    final int bonusGroupsBefore = state.solvedTiles.length ~/ Xp.tilesPerBonus;
    final int bonusGroupsAfter = solved.length ~/ Xp.tilesPerBonus;
    final int xpGain =
        Xp.correctTile +
        (bonusGroupsAfter - bonusGroupsBefore) * Xp.threeTileBonus;

    final bool fast = elapsed.inMinutes <= 5;
    final bool usedClue = state.cluesBought.contains(key);

    final GamificationState next = state.copyWith(
      xp: _clampXp(state.xp + xpGain),
      solvedTiles: solved,
      clearedLevels: levels,
      fastClears: state.fastClears + (fast ? 1 : 0),
      clearsWithoutClue: state.clearsWithoutClue + (usedClue ? 0 : 1),
      hexClears: state.hexClears + (usedHex ? 1 : 0),
    );
    return _finalize(studentId, next, state.achievements);
  }

  /// Adds XP directly. Used by the temporary teacher-PIN cheat.
  Future<XpUpdate?> grantXp({
    required String studentId,
    required int amount,
  }) async {
    if (amount <= 0) {
      return null;
    }
    final GamificationState state = await _read(studentId);
    final GamificationState next = state.copyWith(
      xp: _clampXp(state.xp + amount),
    );
    return _finalize(studentId, next, state.achievements);
  }

  Future<void> markResetUsed(String studentId) async {
    final GamificationState state = await _read(studentId);
    if (state.resetUsed) {
      return;
    }
    await _write(studentId, state.copyWith(resetUsed: true));
  }

  Future<void> resetForStudent(String studentId) =>
      _ref.read(settingsRepositoryProvider).remove(_gamificationKey(studentId));
}
