import 'package:flutter/material.dart';

import '../domain/settings_repository.dart';

class AppPreferences {
  const AppPreferences(this._settings);

  final SettingsRepository _settings;

  static const String themeModeKey = 'theme_mode';
  static const String activeStudentIdKey = 'active_student_id';

  Future<ThemeMode> readThemeMode() async {
    final String? raw = await _settings.read(themeModeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> writeThemeMode(ThemeMode mode) {
    return _settings.write(themeModeKey, mode.name);
  }

  Future<String?> readActiveStudentId() {
    return _settings.read(activeStudentIdKey);
  }

  Future<void> writeActiveStudentId(String? id) {
    if (id == null) {
      return _settings.remove(activeStudentIdKey);
    }
    return _settings.write(activeStudentIdKey, id);
  }
}
