import 'package:flutter/foundation.dart';

@immutable
class BoxProgress {
  const BoxProgress({
    required this.studentId,
    required this.levelNumber,
    required this.boxId,
    required this.bestScore,
    required this.attemptCount,
    required this.completed,
    required this.updatedAt,
    this.completedAt,
  });

  final String studentId;
  final int levelNumber;
  final String boxId;
  final int bestScore;
  final int attemptCount;
  final bool completed;
  final DateTime? completedAt;
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) {
    return other is BoxProgress &&
        other.studentId == studentId &&
        other.levelNumber == levelNumber &&
        other.boxId == boxId &&
        other.bestScore == bestScore &&
        other.attemptCount == attemptCount &&
        other.completed == completed &&
        other.completedAt == completedAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    studentId,
    levelNumber,
    boxId,
    bestScore,
    attemptCount,
    completed,
    completedAt,
    updatedAt,
  );

  @override
  String toString() =>
      'BoxProgress($studentId, L$levelNumber/$boxId, $bestScore, '
      'completed=$completed)';
}
