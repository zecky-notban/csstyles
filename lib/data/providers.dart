import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../data/repositories/drift_settings_repository.dart';
import '../data/repositories/drift_student_repository.dart';
import '../features/profiles/domain/student_repository.dart';
import '../features/settings/application/app_preferences.dart';
import '../features/settings/domain/settings_repository.dart';
import '../services/teacher_approval_service.dart';

final Provider<AppDatabase> databaseProvider = Provider<AppDatabase>((Ref ref) {
  final AppDatabase database = AppDatabase.open();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final Provider<StudentRepository> studentRepositoryProvider =
    Provider<StudentRepository>((Ref ref) {
      return DriftStudentRepository(ref.watch(databaseProvider));
    });

final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>((Ref ref) {
      return DriftSettingsRepository(ref.watch(databaseProvider));
    });

final Provider<AppPreferences> appPreferencesProvider =
    Provider<AppPreferences>(
      (Ref ref) => AppPreferences(ref.watch(settingsRepositoryProvider)),
    );

final Provider<TeacherApprovalService> teacherApprovalServiceProvider =
    Provider<TeacherApprovalService>((Ref ref) {
      return TeacherApprovalService(ref.watch(settingsRepositoryProvider));
    });

final StreamProvider<bool> teacherPinConfiguredProvider = StreamProvider<bool>(
  (Ref ref) => Stream<bool>.value(true),
);
