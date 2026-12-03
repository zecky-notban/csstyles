import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../../features/progress/domain/box_progress.dart';
import '../../features/progress/domain/progress_repository.dart';

class DriftProgressRepository implements ProgressRepository {
  DriftProgressRepository(this._database);

  final AppDatabase _database;

  @override
  Stream<List<BoxProgress>> watchForStudent(String studentId) {
    final SimpleSelectStatement<$BoxProgressEntriesTable, BoxProgressEntry>
    query = _database.select(_database.boxProgressEntries)
      ..where(
        ($BoxProgressEntriesTable table) => table.studentId.equals(studentId),
      )
      ..orderBy(<OrderingTerm Function($BoxProgressEntriesTable)>[
        ($BoxProgressEntriesTable table) => OrderingTerm.asc(table.levelNumber),
        ($BoxProgressEntriesTable table) => OrderingTerm.asc(table.boxId),
      ]);

    return query.watch().map(
      (List<BoxProgressEntry> rows) =>
          rows.map(_toDomain).toList(growable: false),
    );
  }

  @override
  Future<BoxProgress?> find({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    final BoxProgressEntry? row =
        await (_database.select(_database.boxProgressEntries)..where(
              ($BoxProgressEntriesTable table) =>
                  table.studentId.equals(studentId) &
                  table.levelNumber.equals(levelNumber) &
                  table.boxId.equals(boxId),
            ))
            .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<BoxProgress> markCompleted({
    required String studentId,
    required int levelNumber,
    required String boxId,
  }) async {
    _validateLevel(levelNumber);
    if (boxId.trim().isEmpty) {
      throw ArgumentError.value(boxId, 'boxId', 'must not be empty');
    }

    return _database.transaction(() async {
      final BoxProgressEntry? existing =
          await (_database.select(_database.boxProgressEntries)..where(
                ($BoxProgressEntriesTable table) =>
                    table.studentId.equals(studentId) &
                    table.levelNumber.equals(levelNumber) &
                    table.boxId.equals(boxId),
              ))
              .getSingleOrNull();

      final DateTime now = DateTime.now().toUtc();
      final int attemptCount = (existing?.attemptCount ?? 0) + 1;
      // Keep the first completion time, so retries do not rewrite it.
      final DateTime completedAt = existing?.completedAt ?? now;

      await _database
          .into(_database.boxProgressEntries)
          .insertOnConflictUpdate(
            BoxProgressEntriesCompanion.insert(
              studentId: studentId,
              levelNumber: levelNumber,
              boxId: boxId,
              attemptCount: Value<int>(attemptCount),
              completed: const Value<bool>(true),
              completedAt: Value<DateTime?>(completedAt),
              updatedAt: now,
            ),
          );

      final BoxProgressEntry stored =
          await (_database.select(_database.boxProgressEntries)..where(
                ($BoxProgressEntriesTable table) =>
                    table.studentId.equals(studentId) &
                    table.levelNumber.equals(levelNumber) &
                    table.boxId.equals(boxId),
              ))
              .getSingle();
      return _toDomain(stored);
    });
  }

  @override
  Future<void> resetForStudent(String studentId) async {
    await (_database.delete(_database.boxProgressEntries)..where(
          ($BoxProgressEntriesTable table) => table.studentId.equals(studentId),
        ))
        .go();
  }

  void _validateLevel(int value) {
    if (value < 1 || value > 6) {
      throw ArgumentError.value(
        value,
        'levelNumber',
        'must be between 1 and 6',
      );
    }
  }

  BoxProgress _toDomain(BoxProgressEntry row) {
    return BoxProgress(
      studentId: row.studentId,
      levelNumber: row.levelNumber,
      boxId: row.boxId,
      bestScore: row.bestScore,
      attemptCount: row.attemptCount,
      completed: row.completed,
      completedAt: row.completedAt,
      updatedAt: row.updatedAt,
    );
  }
}
