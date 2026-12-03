import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_progress_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/progress/domain/box_progress.dart';
import 'package:css_mystery_game/features/progress/domain/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late ProgressRepository repository;
  late DriftStudentRepository students;
  late StudentProfile ada;

  setUp(() async {
    database = AppDatabase.inMemory();
    repository = DriftProgressRepository(database);
    students = DriftStudentRepository(database);
    ada = await students.create(displayName: 'Ada');
  });

  tearDown(() async {
    await database.close();
  });

  test('completing a box stores it as cleared with a timestamp', () async {
    final BoxProgress result = await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    expect(result.completed, isTrue);
    expect(result.completedAt, isNotNull);
    expect(result.attemptCount, 1);

    final BoxProgress? stored = await repository.find(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );
    expect(stored, isNotNull);
    expect(stored!.completed, isTrue);
  });

  test('completing again keeps the first completion time', () async {
    final BoxProgress first = await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );
    final DateTime firstCompletedAt = first.completedAt!;

    final BoxProgress second = await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    expect(second.completed, isTrue);
    expect(second.completedAt, firstCompletedAt);
    expect(second.attemptCount, 2);
  });

  test('progress is isolated per student', () async {
    final StudentProfile grace = await students.create(displayName: 'Grace');

    await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    expect(
      await repository.find(
        studentId: grace.id,
        levelNumber: 1,
        boxId: 'mbox1',
      ),
      isNull,
    );
    expect(
      await repository.find(studentId: ada.id, levelNumber: 1, boxId: 'mbox1'),
      isNotNull,
    );
  });

  test('watchForStudent emits only that student in level order', () async {
    final StudentProfile grace = await students.create(displayName: 'Grace');

    await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 2,
      boxId: 'mbox2',
    );
    await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );
    await repository.markCompleted(
      studentId: grace.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    final List<BoxProgress> rows = await repository
        .watchForStudent(ada.id)
        .first;

    expect(rows, hasLength(2));
    expect(rows.first.levelNumber, 1);
    expect(rows.last.levelNumber, 2);
  });

  test('reset removes only the requested student progress', () async {
    final StudentProfile grace = await students.create(displayName: 'Grace');

    await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );
    await repository.markCompleted(
      studentId: grace.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    await repository.resetForStudent(ada.id);

    expect(await repository.watchForStudent(ada.id).first, isEmpty);
    expect(await repository.watchForStudent(grace.id).first, hasLength(1));
  });

  test('deleting a student cascades to their progress', () async {
    await repository.markCompleted(
      studentId: ada.id,
      levelNumber: 1,
      boxId: 'mbox1',
    );

    await students.delete(ada.id);

    final rows = await database.select(database.boxProgressEntries).get();
    expect(rows, isEmpty);
  });

  test('rejects invalid levels and empty box ids', () async {
    await expectLater(
      repository.markCompleted(
        studentId: ada.id,
        levelNumber: 0,
        boxId: 'mbox1',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.markCompleted(studentId: ada.id, levelNumber: 1, boxId: '   '),
      throwsArgumentError,
    );
  });
}
