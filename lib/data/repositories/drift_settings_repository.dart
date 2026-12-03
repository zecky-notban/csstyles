import '../../data/database/app_database.dart';
import '../../features/settings/domain/settings_repository.dart';

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._database);

  final AppDatabase _database;

  @override
  Stream<String?> watch(String key) {
    return (_database.select(_database.appSettings)
          ..where(($AppSettingsTable table) => table.key.equals(key)))
        .watchSingleOrNull()
        .map((AppSetting? row) => row?.value);
  }

  @override
  Future<String?> read(String key) async {
    final AppSetting? row =
        await (_database.select(_database.appSettings)
              ..where(($AppSettingsTable table) => table.key.equals(key)))
            .getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> write(String key, String value) async {
    await _database
        .into(_database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  @override
  Future<void> remove(String key) async {
    await (_database.delete(
      _database.appSettings,
    )..where(($AppSettingsTable table) => table.key.equals(key))).go();
  }
}
