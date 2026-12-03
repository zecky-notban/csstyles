import 'package:drift/drift.dart';

import '../../core/errors/app_failure.dart';
import '../../core/utils/identity.dart';
import '../../data/database/app_database.dart';
import '../../features/profiles/domain/student_profile.dart';
import '../../features/profiles/domain/student_repository.dart';

class DriftStudentRepository implements StudentRepository {
  DriftStudentRepository(this._database);

  final AppDatabase _database;

  static const int _maxNameLength = 32;

  @override
  Stream<List<StudentProfile>> watchAll() {
    final SimpleSelectStatement<$StudentsTable, Student> query =
        _database.select(_database.students)
          ..orderBy(<OrderingTerm Function($StudentsTable)>[
            ($StudentsTable table) => OrderingTerm(
              expression: table.lastActiveAt,
              mode: OrderingMode.desc,
              nulls: NullsOrder.last,
            ),
            ($StudentsTable table) => OrderingTerm(
              expression: table.createdAt,
              mode: OrderingMode.desc,
            ),
          ]);

    return query.watch().map(
      (List<Student> rows) => rows.map(_toProfile).toList(growable: false),
    );
  }

  @override
  Future<List<StudentProfile>> readAll() async {
    final List<Student> rows = await _database.select(_database.students).get();
    return rows.map(_toProfile).toList(growable: false);
  }

  @override
  Future<StudentProfile?> findById(String id) async {
    final Student? row = await (_database.select(
      _database.students,
    )..where(($StudentsTable table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toProfile(row);
  }

  @override
  Future<StudentProfile> create({required String displayName}) async {
    final String name = _validatedName(displayName);

    return _database.transaction(() async {
      await _ensureNameAvailable(name);

      final DateTime now = DateTime.now().toUtc();
      final String id = generateLocalId('stu');

      await _database
          .into(_database.students)
          .insert(
            StudentsCompanion.insert(
              id: id,
              displayName: name,
              createdAt: now,
              lastActiveAt: Value<DateTime>(now),
            ),
          );

      return StudentProfile(
        id: id,
        displayName: name,
        createdAt: now,
        lastActiveAt: now,
      );
    });
  }

  @override
  Future<StudentProfile> rename({
    required String id,
    required String displayName,
  }) async {
    final String name = _validatedName(displayName);

    return _database.transaction(() async {
      final Student? current =
          await (_database.select(_database.students)
                ..where(($StudentsTable table) => table.id.equals(id)))
              .getSingleOrNull();

      if (current == null) {
        throw const AppFailure('That profile no longer exists.');
      }

      await _ensureNameAvailable(name, excludingId: id);

      await (_database.update(_database.students)
            ..where(($StudentsTable table) => table.id.equals(id)))
          .write(StudentsCompanion(displayName: Value<String>(name)));

      return _toProfile(current).copyWith(displayName: name);
    });
  }

  @override
  Future<void> delete(String id) async {
    await (_database.delete(
      _database.students,
    )..where(($StudentsTable table) => table.id.equals(id))).go();
  }

  @override
  Future<StudentProfile> markActive(String id) async {
    final DateTime now = DateTime.now().toUtc();

    final int updated =
        await (_database.update(_database.students)
              ..where(($StudentsTable table) => table.id.equals(id)))
            .write(StudentsCompanion(lastActiveAt: Value<DateTime>(now)));

    if (updated == 0) {
      throw const AppFailure('That profile no longer exists.');
    }

    final StudentProfile? profile = await findById(id);
    if (profile == null) {
      throw const AppFailure('That profile no longer exists.');
    }
    return profile;
  }

  Future<void> _ensureNameAvailable(String name, {String? excludingId}) async {
    final Student? existing =
        await (_database.select(_database.students)
              ..where(
                ($StudentsTable table) =>
                    table.displayName.lower().equals(name.toLowerCase()),
              )
              ..limit(1))
            .getSingleOrNull();

    if (existing != null && existing.id != excludingId) {
      throw AppFailure('A profile named "$name" already exists.');
    }
  }

  String _validatedName(String raw) {
    final String name = normalizeDisplayName(raw);
    if (name.isEmpty) {
      throw const AppFailure('Enter a name for the profile.');
    }
    if (name.length > _maxNameLength) {
      throw const AppFailure(
        'Use 32 characters or fewer for the profile name.',
      );
    }
    return name;
  }

  StudentProfile _toProfile(Student row) {
    return StudentProfile(
      id: row.id,
      displayName: row.displayName,
      createdAt: row.createdAt,
      lastActiveAt: row.lastActiveAt,
    );
  }
}
