import 'dart:io';

import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  group('in-memory database', () {
    late AppDatabase database;

    setUp(() {
      database = AppDatabase.inMemory();
    });

    tearDown(() async {
      await database.close();
    });

    test('opens schema version 2 with the expected tables', () async {
      expect(database.schemaVersion, 2);
      expect(await database.isHealthy(), isTrue);

      final rows = await database
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
          )
          .get();
      final Set<String> tables = rows
          .map((row) => row.read<String>('name'))
          .toSet();

      expect(
        tables,
        containsAll(<String>[
          'students',
          'app_settings',
          'box_progress_entries',
        ]),
      );
    });

    test('box progress references the student with a cascade delete', () async {
      final rows = await database
          .customSelect('PRAGMA foreign_key_list(box_progress_entries)')
          .get();

      expect(rows, hasLength(1));
      expect(rows.single.read<String>('table'), 'students');
      expect(rows.single.read<String>('from'), 'student_id');
      expect(rows.single.read<String>('on_delete'), 'CASCADE');
    });

    test('enables foreign key enforcement for the connection', () async {
      await database.isHealthy();

      final rows = await database.customSelect('PRAGMA foreign_keys').get();

      expect(rows.single.read<int>('foreign_keys'), 1);
    });

    test('enables write-ahead logging', () async {
      await database.isHealthy();

      final rows = await database.customSelect('PRAGMA journal_mode').get();

      expect(rows.single.read<String>('journal_mode'), isNotEmpty);
    });
  });

  test('upgrades a version 1 database without losing profiles', () async {
    final Directory directory = await Directory.systemTemp.createTemp(
      'css_mystery_migration',
    );
    addTearDown(() => directory.delete(recursive: true));

    final File file = File(p.join(directory.path, 'upgrade.sqlite'));

    final Database legacy = sqlite3.open(file.path);
    legacy.execute('''
      CREATE TABLE students (
        id TEXT NOT NULL PRIMARY KEY,
        display_name TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        last_active_at INTEGER NULL
      );
    ''');
    legacy.execute('''
      CREATE TABLE app_settings (
        key TEXT NOT NULL PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      );
    ''');
    legacy.execute("INSERT INTO students VALUES ('stu_legacy', 'Ada', 1, 1);");
    legacy.execute('PRAGMA user_version = 1;');
    legacy.close();

    final AppDatabase upgraded = AppDatabase(NativeDatabase(file));
    addTearDown(upgraded.close);

    final int version =
        (await upgraded.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version');
    expect(version, 2);

    final rows = await upgraded
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
        )
        .get();
    final Set<String> tables = rows
        .map((row) => row.read<String>('name'))
        .toSet();
    expect(tables, contains('box_progress_entries'));

    final profile = await upgraded
        .customSelect(
          "SELECT display_name FROM students WHERE id = 'stu_legacy'",
        )
        .getSingle();
    expect(profile.read<String>('display_name'), 'Ada');
  });
}
