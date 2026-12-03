import 'box_progress.dart';

abstract interface class ProgressRepository {
  Stream<List<BoxProgress>> watchForStudent(String studentId);

  Future<BoxProgress?> find({
    required String studentId,
    required int levelNumber,
    required String boxId,
  });

  /// Marks [boxId] as cleared. The app has no scoring, so only completion is
  /// stored.
  Future<BoxProgress> markCompleted({
    required String studentId,
    required int levelNumber,
    required String boxId,
  });

  Future<void> resetForStudent(String studentId);
}
