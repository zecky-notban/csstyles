import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/features/settings/application/app_preferences.dart';
import 'package:css_mystery_game/features/settings/domain/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late SettingsRepository repository;

  setUp(() {
    database = AppDatabase.inMemory();
    repository = DriftSettingsRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('writes, overwrites, and removes a value', () async {
    expect(await repository.read('key'), isNull);

    await repository.write('key', 'first');
    expect(await repository.read('key'), 'first');

    await repository.write('key', 'second');
    expect(await repository.read('key'), 'second');

    await repository.remove('key');
    expect(await repository.read('key'), isNull);
  });

  test('watch emits the current and updated value', () async {
    await repository.write('key', 'initial');

    expect(await repository.watch('key').first, 'initial');

    await repository.write('key', 'updated');
    expect(await repository.watch('key').first, 'updated');
  });

  group('AppPreferences', () {
    late AppPreferences preferences;

    setUp(() {
      preferences = AppPreferences(repository);
    });

    test('defaults the theme to system', () async {
      expect(await preferences.readThemeMode(), ThemeMode.system);
    });

    test('round-trips the theme mode', () async {
      await preferences.writeThemeMode(ThemeMode.dark);
      expect(await preferences.readThemeMode(), ThemeMode.dark);

      await preferences.writeThemeMode(ThemeMode.light);
      expect(await preferences.readThemeMode(), ThemeMode.light);
    });

    test('round-trips the active student id and clears it', () async {
      expect(await preferences.readActiveStudentId(), isNull);

      await preferences.writeActiveStudentId('stu_123');
      expect(await preferences.readActiveStudentId(), 'stu_123');

      await preferences.writeActiveStudentId(null);
      expect(await preferences.readActiveStudentId(), isNull);
    });

    test('ignores an unknown stored theme value', () async {
      await repository.write(AppPreferences.themeModeKey, 'sepia');
      expect(await preferences.readThemeMode(), ThemeMode.system);
    });
  });
}
