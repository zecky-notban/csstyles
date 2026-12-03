import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/profiles/domain/student_repository.dart';
import 'package:css_mystery_game/features/settings/application/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('creating a profile opens the dashboard', (
    WidgetTester tester,
  ) async {
    final AppDatabase database = await pumpApp(tester, withContent: true);

    expect(find.text('No profiles yet'), findsOneWidget);

    await tester.tap(find.text('Create a profile'));
    await pumpFrames(tester);
    await tester.enterText(find.byType(TextField), 'Ada');
    await tester.tap(find.text('Create'));
    await pumpFrames(tester);

    expect(find.text('Hi, Ada!'), findsOneWidget);

    final AppPreferences preferences = AppPreferences(
      DriftSettingsRepository(database),
    );
    final String? activeId = await preferences.readActiveStudentId();
    expect(activeId, isNotNull);

    final StudentRepository repository = DriftStudentRepository(database);
    final StudentProfile? stored = await repository.findById(activeId!);
    expect(stored, isNotNull);
    expect(stored!.displayName, 'Ada');

    await finish(tester);
  });
}
