import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: <Type>[Students, AppSettings, BoxProgressEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open() => AppDatabase(openConnection());

  factory AppDatabase.inMemory() => AppDatabase(inMemoryConnection());

  static const String fileName = 'css_mystery_game.sqlite';

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      if (from < 2) {
        await migrator.createTable(boxProgressEntries);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');

      await customStatement('PRAGMA journal_mode = WAL');
    },
  );

  Future<bool> isHealthy() async {
    try {
      await customSelect('SELECT 1').getSingle();
      return true;
    } catch (_) {
      return false;
    }
  }
}
