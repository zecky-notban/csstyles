import 'dart:convert';

import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/repositories/drift_progress_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_settings_repository.dart';
import 'package:css_mystery_game/data/repositories/drift_student_repository.dart';
import 'package:css_mystery_game/features/levels/presentation/mystery_block.dart';
import 'package:css_mystery_game/features/profiles/domain/student_profile.dart';
import 'package:css_mystery_game/features/progress/application/active_attempt_controller.dart';
import 'package:css_mystery_game/features/progress/domain/active_attempt.dart';
import 'package:css_mystery_game/features/settings/application/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<(AppDatabase, StudentProfile)> _seedStudent() async {
  final AppDatabase database = AppDatabase.inMemory();
  final StudentProfile student = await DriftStudentRepository(database)
      .create(displayName: 'Ada');
  await AppPreferences(DriftSettingsRepository(database))
      .writeActiveStudentId(student.id);
  return (database, student);
}

Future<void> _seedAttempt(
  AppDatabase database,
  StudentProfile student, {
  required bool locked,
  required String bootId,
}) async {
  await DriftSettingsRepository(database).write(
    activeAttemptKey(student.id),
    ActiveAttempt(
      levelNumber: 1,
      boxId: 'mbox1',
      startedAt: DateTime.utc(2026, 1, 1, 12),
      locked: locked,
      bootId: bootId,
    ).encode(),
  );
}

String _twoBoxLevelJson() => jsonEncode(<String, Object?>{
  'schemaVersion': 1,
  'level': 1,
  'title': 'Color Code',
  'subtitle': 'Test level.',
  'boxes': <Map<String, Object?>>[
    for (final (String id, String title) in <(String, String)>[
      ('mbox1', 'Font Color'),
      ('mbox2', 'Second Tile'),
    ])
      <String, Object?>{
        'id': id,
        'title': title,
        'teaser': 'A teaser.',
        'brief': 'A mission.',
        'clue': 'A clue.',
        'starterHtml': '<p id="target">Hi</p>',
        'starterCss': 'body { margin: 0; }',
        'checks': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'c1',
            'label': 'Text is red',
            'selector': '#target',
            'property': 'color',
            'expected': 'red',
          },
        ],
      },
  ],
});

Future<void> _openFirstBox(WidgetTester tester) async {
  await tester.tap(find.textContaining('Start Level'));
  await pumpFrames(tester);
  await tester.tap(find.byType(MysteryBlock).first);
  await pumpFrames(tester);

  final Finder gotIt = find.text('Got it');
  if (gotIt.evaluate().isNotEmpty) {
    await tester.tap(gotIt);
    await pumpFrames(tester, frames: 5);
  }
}

void main() {
  testWidgets('an attempt from a previous run opens locked', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await _seedAttempt(database, student, locked: false, bootId: 'old-run');

    await pumpApp(
      tester,
      withContent: true,
      database: database,
      bootId: 'new-run',
    );

    expect(find.text('Challenge locked'), findsOneWidget);
    expect(find.text('Unlock with teacher PIN'), findsOneWidget);
    expect(
      find.textContaining('Give up & choose another tile'),
      findsOneWidget,
    );

    await finish(tester);
  });

  testWidgets('a locked attempt on a cleared tile does not lock the app', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await DriftProgressRepository(database)
        .markCompleted(studentId: student.id, levelNumber: 1, boxId: 'mbox1');
    // A stale attempt can be left on a tile that was already cleared. It must
    // be ignored instead of covering every screen in the lock overlay.
    await _seedAttempt(database, student, locked: true, bootId: 'current');

    await pumpApp(
      tester,
      withContent: true,
      database: database,
      bootId: 'current',
    );

    expect(find.text('Challenge locked'), findsNothing);
    expect(find.text('Unlock with teacher PIN'), findsNothing);
    expect(find.textContaining('Start Level'), findsOneWidget);

    await finish(tester);
  });

  testWidgets('a stale attempt on a cleared tile does not lock the tiles', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await DriftProgressRepository(database)
        .markCompleted(studentId: student.id, levelNumber: 1, boxId: 'mbox1');
    // The ghost attempt was left on a cleared tile of another level. It used
    // to block every tile of the level the student opened.
    await DriftProgressRepository(database)
        .markCompleted(studentId: student.id, levelNumber: 2, boxId: 'mbox1');
    await DriftSettingsRepository(database).write(
      activeAttemptKey(student.id),
      ActiveAttempt(
        levelNumber: 2,
        boxId: 'mbox1',
        startedAt: DateTime.utc(2026, 1, 1, 12),
        locked: true,
        bootId: 'old-run',
      ).encode(),
    );

    await pumpApp(
      tester,
      database: database,
      bootId: 'current',
      content: <String, String>{
        'assets/challenges/level_1/level_1.json': _twoBoxLevelJson(),
      },
    );

    await tester.tap(find.textContaining('Start Level'));
    await pumpFrames(tester);

    expect(find.text('LOCKED'), findsNothing);
    expect(find.text('CLEARED'), findsOneWidget);

    final List<MysteryBlock> blocks = tester
        .widgetList<MysteryBlock>(find.byType(MysteryBlock))
        .toList(growable: false);
    final int openIndex = blocks.indexWhere(
      (MysteryBlock block) => !block.completed,
    );
    expect(openIndex, isNonNegative);

    await tester.tap(find.byType(MysteryBlock).at(openIndex));
    await pumpFrames(tester);

    final Finder gotIt = find.text('Got it');
    if (gotIt.evaluate().isNotEmpty) {
      await tester.tap(gotIt);
      await pumpFrames(tester, frames: 5);
    }
    expect(find.text('Second Tile'), findsWidgets);

    // The ghost attempt is gone and the opened tile owns the attempt now.
    final ActiveAttempt? stored = ActiveAttempt.decode(
      await DriftSettingsRepository(database)
          .read(activeAttemptKey(student.id)),
    );
    expect(stored?.levelNumber, 1);

    await finish(tester);
  });

  testWidgets('giving up while locked is free and counts a give-up', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await _seedAttempt(database, student, locked: true, bootId: 'current');

    await pumpApp(
      tester,
      withContent: true,
      database: database,
      bootId: 'current',
    );

    await tester.tap(find.text('Give up & choose another tile'));
    await pumpFrames(tester, frames: 5);
    await tester.tap(find.text('Yes, give up'));
    await pumpFrames(tester);

    expect(find.text('Challenge locked'), findsNothing);
    expect(find.text('GIVEN UP'), findsOneWidget);

    final String? raw = await DriftSettingsRepository(database)
        .read('box_usage_${student.id}');
    expect(raw, isNotNull);
    final Map<String, dynamic> usage = (jsonDecode(raw!) as Map)
        .cast<String, dynamic>();
    expect(usage['1']['abandoned'], contains('mbox1'));
    expect(
      await DriftSettingsRepository(database)
          .read(activeAttemptKey(student.id)),
      isNull,
    );

    await finish(tester);
  });

  testWidgets('the teacher PIN unlocks the box and reopens the editor', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await _seedAttempt(database, student, locked: true, bootId: 'current');

    await pumpApp(
      tester,
      withContent: true,
      database: database,
      bootId: 'current',
    );

    await tester.tap(find.text('Unlock with teacher PIN'));
    await pumpFrames(tester, frames: 5);
    await tester.enterText(find.byType(TextField), '731905');
    await tester.tap(find.text('Unlock & continue'));
    await pumpFrames(tester);

    expect(find.text('Challenge locked'), findsNothing);
    expect(find.text('Font Color'), findsWidgets);

    final String? raw = await DriftSettingsRepository(database)
        .read(activeAttemptKey(student.id));
    expect(raw, isNotNull);
    expect(ActiveAttempt.decode(raw)?.locked, isFalse);

    await finish(tester);
  });

  testWidgets('a wrong teacher PIN keeps the box locked', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await _seedAttempt(database, student, locked: true, bootId: 'current');

    await pumpApp(
      tester,
      withContent: true,
      database: database,
      bootId: 'current',
    );

    await tester.tap(find.text('Unlock with teacher PIN'));
    await pumpFrames(tester, frames: 5);
    await tester.enterText(find.byType(TextField), '000000');
    await tester.tap(find.text('Unlock & continue'));
    await pumpFrames(tester, frames: 5);

    expect(find.text('That PIN is not correct.'), findsOneWidget);
    expect(find.text('Unlock & continue'), findsOneWidget);

    await finish(tester);
  });

  testWidgets('leaving the editor asks for confirmation without a PIN', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await pumpApp(tester, withContent: true, database: database);

    await _openFirstBox(tester);
    await tester.tap(find.byTooltip('Back'));
    await pumpFrames(tester, frames: 5);

    expect(find.text('Give up this tile?'), findsOneWidget);
    expect(find.text('Keep solving'), findsOneWidget);
    expect(find.text('Six-digit teacher PIN'), findsNothing);

    await tester.tap(find.text('Give up'));
    await pumpFrames(tester);

    final String? raw = await DriftSettingsRepository(database)
        .read('box_usage_${student.id}');
    expect(raw, contains('mbox1'));
    expect(
      await DriftSettingsRepository(database)
          .read(activeAttemptKey(student.id)),
      isNull,
    );

    await finish(tester);
  });

  testWidgets('backgrounding the app locks the active box', (
    WidgetTester tester,
  ) async {
    final (AppDatabase database, StudentProfile student) = await _seedStudent();
    await pumpApp(tester, withContent: true, database: database);

    await _openFirstBox(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await pumpFrames(tester, frames: 5);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFrames(tester);

    expect(find.text('Challenge locked'), findsOneWidget);

    final String? raw = await DriftSettingsRepository(database)
        .read(activeAttemptKey(student.id));
    expect(raw, isNotNull);
    expect(ActiveAttempt.decode(raw)?.locked, isTrue);

    await finish(tester);
  });
}
