import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/levels/presentation/mystery_block.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/settings/application/app_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('dashboard opens Level 1 and lists its boxes', (
    WidgetTester tester,
  ) async {
    final AppDatabase database = AppDatabase.inMemory();

    final StudentProfile student = await DriftStudentRepository(database)
        .create(displayName: 'Ada');
    await AppPreferences(DriftSettingsRepository(database))
        .writeActiveStudentId(student.id);

    await pumpApp(tester, withContent: true, database: database);

    expect(find.text('Hi, Ada!'), findsOneWidget);

    await tester.tap(find.textContaining('Start Level'));
    await pumpFrames(tester);

    expect(find.byType(MysteryBlock), findsWidgets);

    await finish(tester);
  });
}
