import 'dart:convert';

import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/settings/application/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<AppDatabase> _seedStudentWithBadge() async {
  final AppDatabase database = AppDatabase.inMemory();
  final StudentProfile student = await DriftStudentRepository(database)
      .create(displayName: 'Ada');
  final DriftSettingsRepository settings = DriftSettingsRepository(database);
  await AppPreferences(settings).writeActiveStudentId(student.id);
  await settings.write(
    'gamification_${student.id}',
    jsonEncode(<String, Object?>{
      'xp': 25,
      'achievements': <String>['first_open'],
      'openedTiles': <String>['1:mbox1'],
      'solvedTiles': <String>[],
      'firstOpenRewarded': true,
    }),
  );
  return database;
}

void main() {
  testWidgets('the achievements page shows locked and unlocked badges', (
    WidgetTester tester,
  ) async {
    final AppDatabase database = await _seedStudentWithBadge();
    await pumpApp(tester, withContent: true, database: database);

    await tester.tap(find.byIcon(Icons.emoji_events_outlined));
    await pumpFrames(tester);

    expect(find.text('Badge collection'), findsOneWidget);
    expect(find.text('First Tile'), findsOneWidget);
    expect(find.text('Tile Breaker'), findsOneWidget);
    expect(find.text('Unlocked'), findsOneWidget);
    expect(find.text('Locked'), findsWidgets);
    expect(find.text('1 of 13'), findsOneWidget);
    expect(find.text('0 / 10'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);
    expect(find.text('Buy your first clue with XP.'), findsOneWidget);

    await finish(tester);
  });
}
