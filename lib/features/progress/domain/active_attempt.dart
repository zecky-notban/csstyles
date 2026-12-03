import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A challenge the student has opened and not yet finished or given up.
///
/// The attempt is persisted so that leaving the app cannot be used to escape a
/// box. [bootId] records which run of the app created the attempt: an attempt
/// from an earlier run is always treated as locked, even if the app was killed
/// before it could write [locked].
@immutable
class ActiveAttempt {
  const ActiveAttempt({
    required this.levelNumber,
    required this.boxId,
    required this.startedAt,
    required this.locked,
    required this.bootId,
  });

  final int levelNumber;
  final String boxId;
  final DateTime startedAt;
  final bool locked;
  final String bootId;

  bool isLockedForBoot(String currentBootId) =>
      locked || bootId.isEmpty || bootId != currentBootId;

  ActiveAttempt normalizedForBoot(String currentBootId) {
    return isLockedForBoot(currentBootId) ? copyWith(locked: true) : this;
  }

  ActiveAttempt copyWith({
    int? levelNumber,
    String? boxId,
    DateTime? startedAt,
    bool? locked,
    String? bootId,
  }) {
    return ActiveAttempt(
      levelNumber: levelNumber ?? this.levelNumber,
      boxId: boxId ?? this.boxId,
      startedAt: startedAt ?? this.startedAt,
      locked: locked ?? this.locked,
      bootId: bootId ?? this.bootId,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'level': levelNumber,
      'boxId': boxId,
      'startedAt': startedAt.toIso8601String(),
      'locked': locked,
      'bootId': bootId,
    };
  }

  static ActiveAttempt? fromJson(Map<String, dynamic> json) {
    final Object? rawLevel = json['level'];
    final int? level = rawLevel is int
        ? rawLevel
        : rawLevel is String
        ? int.tryParse(rawLevel)
        : null;
    final String boxId = json['boxId'] is String ? json['boxId'] as String : '';
    if (level == null || level < 1 || boxId.isEmpty) {
      return null;
    }

    final Object? rawStartedAt = json['startedAt'];
    final Object? rawBootId = json['bootId'];
    return ActiveAttempt(
      levelNumber: level,
      boxId: boxId,
      startedAt: rawStartedAt is String
          ? DateTime.tryParse(rawStartedAt) ?? DateTime.now()
          : DateTime.now(),
      locked: json['locked'] == true,
      bootId: rawBootId is String ? rawBootId : '',
    );
  }

  static ActiveAttempt? decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      return fromJson(decoded.cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  String encode() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) {
    return other is ActiveAttempt &&
        other.levelNumber == levelNumber &&
        other.boxId == boxId &&
        other.startedAt == startedAt &&
        other.locked == locked &&
        other.bootId == bootId;
  }

  @override
  int get hashCode =>
      Object.hash(levelNumber, boxId, startedAt, locked, bootId);

  @override
  String toString() =>
      'ActiveAttempt(level: $levelNumber, box: $boxId, locked: $locked)';
}
