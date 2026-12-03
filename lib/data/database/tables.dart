import 'package:drift/drift.dart';

class Students extends Table {
  TextColumn get id => text()();

  TextColumn get displayName => text().withLength(min: 1, max: 32)();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get lastActiveAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class BoxProgressEntries extends Table {
  TextColumn get studentId =>
      text().references(Students, #id, onDelete: KeyAction.cascade)();

  IntColumn get levelNumber => integer()();

  TextColumn get boxId => text()();

  IntColumn get bestScore => integer().withDefault(const Constant(0))();

  IntColumn get attemptCount => integer().withDefault(const Constant(0))();

  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  DateTimeColumn get completedAt => dateTime().nullable()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    studentId,
    levelNumber,
    boxId,
  };
}

class AppSettings extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}
