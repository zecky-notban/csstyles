import 'package:css_mystery_game/core/errors/app_failure.dart';
import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/profiles/domain/student_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late StudentRepository repository;

  setUp(() {
    database = AppDatabase.inMemory();
    repository = DriftStudentRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('create', () {
    test('normalises the display name and marks the profile active', () async {
      final StudentProfile profile = await repository.create(
        displayName: '  Ada   Lovelace  ',
      );

      expect(profile.displayName, 'Ada Lovelace');
      expect(profile.initial, 'A');
      expect(profile.firstName, 'Ada');
      expect(profile.id, startsWith('stu_'));
      expect(profile.lastActiveAt, isNotNull);
      expect(
        DateTime.now().difference(profile.lastActiveAt!).inSeconds.abs(),
        lessThan(5),
      );

      final StudentProfile? stored = await repository.findById(profile.id);
      expect(stored, isNotNull);
      expect(stored!.displayName, 'Ada Lovelace');
    });

    test('rejects an empty name', () async {
      await expectLater(
        repository.create(displayName: '   '),
        throwsA(
          isA<AppFailure>().having(
            (AppFailure failure) => failure.message,
            'message',
            contains('Enter a name'),
          ),
        ),
      );
    });

    test('rejects names longer than 32 characters', () async {
      await expectLater(
        repository.create(displayName: 'a' * 33),
        throwsA(isA<AppFailure>()),
      );
    });

    test('rejects a duplicate name case-insensitively', () async {
      await repository.create(displayName: 'Ada');

      await expectLater(
        repository.create(displayName: 'aDa'),
        throwsA(
          isA<AppFailure>().having(
            (AppFailure failure) => failure.message,
            'message',
            contains('already exists'),
          ),
        ),
      );
    });
  });

  group('rename', () {
    test('updates the stored name', () async {
      final StudentProfile profile = await repository.create(
        displayName: 'Ada',
      );

      final StudentProfile renamed = await repository.rename(
        id: profile.id,
        displayName: ' Ada Byron ',
      );

      expect(renamed.displayName, 'Ada Byron');
      final StudentProfile? stored = await repository.findById(profile.id);
      expect(stored!.displayName, 'Ada Byron');
    });

    test('rejects a name used by another profile', () async {
      final StudentProfile ada = await repository.create(displayName: 'Ada');
      await repository.create(displayName: 'Grace');

      await expectLater(
        repository.rename(id: ada.id, displayName: 'grace'),
        throwsA(isA<AppFailure>()),
      );
    });

    test('allows keeping the same name', () async {
      final StudentProfile ada = await repository.create(displayName: 'Ada');

      final StudentProfile renamed = await repository.rename(
        id: ada.id,
        displayName: 'Ada',
      );

      expect(renamed.displayName, 'Ada');
    });

    test('fails for an unknown profile', () async {
      await expectLater(
        repository.rename(id: 'missing', displayName: 'Nobody'),
        throwsA(isA<AppFailure>()),
      );
    });
  });

  test('delete removes the profile', () async {
    final StudentProfile profile = await repository.create(displayName: 'Ada');

    await repository.delete(profile.id);

    expect(await repository.findById(profile.id), isNull);
  });

  test('markActive updates the activity timestamp', () async {
    final StudentProfile profile = await repository.create(displayName: 'Ada');
    final DateTime earlier = DateTime.now().toUtc().subtract(
      const Duration(hours: 2),
    );
    await (database.update(database.students)
          ..where(($StudentsTable table) => table.id.equals(profile.id)))
        .write(StudentsCompanion(lastActiveAt: Value<DateTime>(earlier)));

    final StudentProfile updated = await repository.markActive(profile.id);

    expect(updated.lastActiveAt!.isAfter(earlier), isTrue);
    expect(updated.lastActiveAt!.isBefore(DateTime.now().toUtc()), isTrue);
  });

  test('markActive fails for an unknown profile', () async {
    await expectLater(
      repository.markActive('missing'),
      throwsA(isA<AppFailure>()),
    );
  });

  test('watchAll orders by recent activity, never-played last', () async {
    final StudentProfile ada = await repository.create(displayName: 'Ada');
    final StudentProfile grace = await repository.create(displayName: 'Grace');
    final StudentProfile never = await repository.create(displayName: 'Linus');

    final DateTime recent = DateTime.now().toUtc();
    await (database.update(database.students)
          ..where(($StudentsTable table) => table.id.equals(ada.id)))
        .write(StudentsCompanion(lastActiveAt: Value<DateTime>(recent)));
    await (database.update(
      database.students,
    )..where(($StudentsTable table) => table.id.equals(grace.id))).write(
      StudentsCompanion(
        lastActiveAt: Value<DateTime>(recent.subtract(const Duration(days: 1))),
      ),
    );
    await (database.update(database.students)
          ..where(($StudentsTable table) => table.id.equals(never.id)))
        .write(const StudentsCompanion(lastActiveAt: Value<DateTime?>(null)));

    final List<StudentProfile> profiles = await repository.watchAll().first;

    expect(
      profiles.map((StudentProfile profile) => profile.displayName).toList(),
      <String>['Ada', 'Grace', 'Linus'],
    );
  });
}
