import 'dart:convert';

import 'package:css_mystery_game/app/app.dart';
import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/providers.dart';
import 'package:css_mystery_game/features/content/application/content_providers.dart';
import 'package:css_mystery_game/features/content/data/challenge_content_loader.dart';
import 'package:css_mystery_game/features/progress/application/active_attempt_controller.dart';
import 'package:css_mystery_game/features/startup/application/startup_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

String sampleLevelJson() => jsonEncode(<String, Object?>{
  'schemaVersion': 1,
  'level': 1,
  'title': 'Color Code',
  'subtitle': 'Test level.',
  'boxes': <Map<String, Object?>>[
    <String, Object?>{
      'id': 'mbox1',
      'title': 'Font Color',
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

Future<AppDatabase> pumpApp(
  WidgetTester tester, {
  bool withContent = false,
  AppDatabase? database,
  String? bootId,
  Map<String, String>? content,
}) async {
  final AppDatabase db = database ?? AppDatabase.inMemory();
  addTearDown(db.close);

  await tester.binding.setSurfaceSize(const Size(900, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        startupRunnerProvider.overrideWithValue(
          FakeStartupRunner(healthyStartupReport),
        ),
        databaseProvider.overrideWithValue(db),
        contentSourceProvider.overrideWithValue(
          InMemoryContentSource(
            content ??
                (withContent
                    ? <String, String>{
                        'assets/challenges/level_1/level_1.json':
                            sampleLevelJson(),
                      }
                    : const <String, String>{}),
          ),
        ),
        if (bootId != null) appBootIdProvider.overrideWithValue(bootId),
      ],
      child: const CssMysteryGameApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump(const Duration(milliseconds: 1500));
  await pumpFrames(tester);
  return db;
}

Future<void> pumpFrames(WidgetTester tester, {int frames = 25}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}
