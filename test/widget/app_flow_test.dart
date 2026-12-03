import 'package:css_mystery_game/app/app.dart';
import 'package:css_mystery_game/data/database/app_database.dart';
import 'package:css_mystery_game/data/providers.dart';
import 'package:css_mystery_game/features/content/application/content_providers.dart';
import 'package:css_mystery_game/features/content/data/challenge_content_loader.dart';
import 'package:css_mystery_game/features/startup/application/startup_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/harness.dart';

Future<void> _pumpWithRunner(
  WidgetTester tester,
  FakeStartupRunner runner,
) async {
  final AppDatabase database = AppDatabase.inMemory();
  addTearDown(database.close);

  await tester.binding.setSurfaceSize(const Size(900, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        startupRunnerProvider.overrideWithValue(runner),
        databaseProvider.overrideWithValue(database),
        contentSourceProvider.overrideWithValue(
          const InMemoryContentSource(<String, String>{}),
        ),
      ],
      child: const CssMysteryGameApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump(const Duration(milliseconds: 1500));
}

void main() {
  testWidgets('splash opens the profile picker', (WidgetTester tester) async {
    await pumpApp(tester);

    expect(find.text("Who's playing?"), findsOneWidget);
    expect(find.text('No profiles yet'), findsOneWidget);

    await finish(tester);
  });

  testWidgets('failed startup checks block navigation', (
    WidgetTester tester,
  ) async {
    await _pumpWithRunner(tester, FakeStartupRunner(failedStartupReport));

    expect(find.text("Who's playing?"), findsNothing);
    expect(find.text('Startup checks failed'), findsOneWidget);
    expect(find.textContaining('Storage is not writable.'), findsOneWidget);

    await finish(tester);
  });
}
