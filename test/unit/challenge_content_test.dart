import 'dart:convert';

import 'package:css_mystery_game/features/content/data/challenge_content_loader.dart';
import 'package:css_mystery_game/features/content/domain/challenge_content.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _check({
  String id = 'check-1',
  String property = 'color',
  String expected = 'rgb(255, 0, 0)',
  int points = 100,
}) {
  return <String, Object?>{
    'id': id,
    'label': 'Text is red',
    'selector': '#target',
    'property': property,
    'expected': expected,
    'points': points,
  };
}

Map<String, Object?> _box({
  String id = 'mbox1',
  List<Map<String, Object?>>? checks,
}) {
  return <String, Object?>{
    'id': id,
    'title': 'Font Color',
    'teaser': 'A short hint.',
    'brief': 'A longer mission statement.',
    'instructions': <String>['Change the color.', 'Reach 70 points.'],
    'starterHtml': '<p id="target">Hello</p>',
    'starterCss': '#target { color: #000000; }',
    'checks': checks ?? <Map<String, Object?>>[_check()],
  };
}

Map<String, Object?> _level({
  int level = 1,
  List<Map<String, Object?>>? boxes,
  int schemaVersion = 1,
  int? passingScore = 70,
}) {
  final Map<String, Object?> levelMap = <String, Object?>{
    'schemaVersion': schemaVersion,
    'level': level,
    'title': 'Color Code',
    'subtitle': 'Three blocks. Three secrets.',
    'boxes': boxes ?? <Map<String, Object?>>[_box()],
  };
  if (passingScore != null) {
    levelMap['passingScore'] = passingScore;
  }
  return levelMap;
}

ChallengeContentLoader _loaderFor(Map<String, Object?> level) {
  return ChallengeContentLoader(
    InMemoryContentSource(<String, String>{
      'assets/challenges/level_1/level_1.json': jsonEncode(level),
    }),
  );
}

Future<ContentLibrary> _load(Map<String, Object?> level) {
  return _loaderFor(level).load();
}

void main() {
  test('loads and parses a valid level pack', () async {
    final ContentLibrary library = await _load(_level());

    expect(library.issues, isEmpty);
    expect(library.installedLevelCount, 1);
    expect(library.boxCount, 1);

    final ChallengeLevel level = library.levels.single;
    expect(level.number, 1);
    expect(level.title, 'Color Code');
    expect(level.passingScore, 70);
    expect(level.totalPoints, 100);

    final MysteryBox box = level.boxes.single;
    expect(box.id, 'mbox1');
    expect(box.instructions, hasLength(2));
    expect(box.instructions.map((SolveInstruction step) => step.text), <String>[
      'Change the color.',
      'Reach 70 points.',
    ]);
    expect(
      box.instructions.every((SolveInstruction step) => !step.isSubtitle),
      isTrue,
    );
    expect(box.maxPoints, 100);
    expect(box.passingScore, 70);
    expect(level.box('mbox1'), same(box));
  });

  test('recognises subtitle lines and preserves their text', () async {
    final Map<String, Object?> box = _box()
      ..['instructions'] = <Object?>[
        'Use External CSS.',
        <String, Object?>{'role': 'sub-title', 'text': 'Both headings'},
        '#subheader Colors',
        '## Spacing',
        <String, Object?>{'text': 'Target #target.', 'role': 'step'},
      ];
    final ContentLibrary library = await _load(
      _level(boxes: <Map<String, Object?>>[box]),
    );

    expect(library.issues, isEmpty);
    final List<SolveInstruction> steps =
        library.levels.single.boxes.single.instructions;
    expect(steps.map((SolveInstruction step) => step.text), <String>[
      'Use External CSS.',
      'Both headings',
      'Colors',
      'Spacing',
      'Target #target.',
    ]);
    expect(steps.map((SolveInstruction step) => step.isSubtitle), <bool>[
      false,
      true,
      true,
      true,
      false,
    ]);
  });

  test('reads the level corner radius and defaults to 20', () async {
    final ContentLibrary defaulted = await _load(_level());
    expect(defaulted.levels.single.cornerRadius, 20);

    final Map<String, Object?> level = _level()..['cornerRadius'] = 20;
    final ContentLibrary parsed = await _load(level);
    expect(parsed.levels.single.cornerRadius, 20);

    final Map<String, Object?> legacy = _level()..['borderRadius'] = 12;
    expect((await _load(legacy)).levels.single.cornerRadius, 12);
  });

  test('defaults the passing score to 70 when omitted', () async {
    final ContentLibrary library = await _load(_level(passingScore: null));
    expect(library.levels.single.passingScore, 70);
    expect(library.levels.single.boxes.single.passingScore, 70);
  });

  test('allows a box-level passing score override', () async {
    final Map<String, Object?> box = _box()..['passingScore'] = 85;
    final ContentLibrary library = await _load(
      _level(boxes: <Map<String, Object?>>[box]),
    );

    expect(library.levels.single.boxes.single.passingScore, 85);
    expect(library.levels.single.passingScore, 70);
  });

  test('reports malformed JSON without throwing', () async {
    final ChallengeContentLoader loader = ChallengeContentLoader(
      const InMemoryContentSource(<String, String>{
        'assets/challenges/level_1/level_1.json': '{not json',
      }),
    );

    final ContentLibrary library = await loader.load();

    expect(library.levels, isEmpty);
    expect(library.issues, hasLength(1));
    expect(library.issues.single.message, contains('Invalid JSON'));
  });

  test('rejects an unsupported schema version', () async {
    final ContentLibrary library = await _load(_level(schemaVersion: 99));

    expect(library.levels, isEmpty);
    expect(
      library.issues.single.message,
      contains('Unsupported schemaVersion'),
    );
  });

  test('rejects a level that does not match its folder', () async {
    final ContentLibrary library = await _load(_level(level: 2));

    expect(library.levels, isEmpty);
    expect(library.issues.single.message, contains('lives in the level_1'));
  });

  test('rejects a level outside 1-6', () async {
    final ChallengeContentLoader loader = ChallengeContentLoader(
      InMemoryContentSource(<String, String>{
        'assets/challenges/level_9/level_9.json': jsonEncode(_level(level: 9)),
      }),
    );

    final ContentLibrary library = await loader.load();
    expect(library.issues, hasLength(1));
    expect(library.issues.single.message, contains('between 1 and 6'));
  });

  test('rejects duplicate box ids', () async {
    final ContentLibrary library = await _load(
      _level(
        boxes: <Map<String, Object?>>[
          _box(id: 'same'),
          _box(id: 'same'),
        ],
      ),
    );

    expect(library.issues.single.message, contains('used more than once'));
  });

  test('points are optional and no longer need to total 100', () async {
    final ContentLibrary library = await _load(
      _level(
        boxes: <Map<String, Object?>>[
          _box(
            checks: <Map<String, Object?>>[
              _check(points: 40),
              _check(id: 'check-2', points: 40),
            ],
          ),
        ],
      ),
    );

    expect(library.issues, isEmpty);
    expect(library.levels.single.boxes.single.checks, hasLength(2));
  });

  test('rejects an unsupported CSS property', () async {
    final ContentLibrary library = await _load(
      _level(
        boxes: <Map<String, Object?>>[
          _box(checks: <Map<String, Object?>>[_check(property: 'animation')]),
        ],
      ),
    );

    expect(library.issues.single.message, contains('not a supported CSS'));
  });

  test('rejects duplicate check ids inside a box', () async {
    final ContentLibrary library = await _load(
      _level(
        boxes: <Map<String, Object?>>[
          _box(
            checks: <Map<String, Object?>>[
              _check(points: 50),
              _check(points: 50),
            ],
          ),
        ],
      ),
    );

    expect(library.issues.single.message, contains('used more than once'));
  });

  test('rejects an empty box list', () async {
    final ContentLibrary library = await _load(
      _level(boxes: <Map<String, Object?>>[]),
    );

    expect(library.issues.single.message, contains('at least one tile'));
  });

  test('rejects a level folder with more than one JSON file', () async {
    final ChallengeContentLoader loader = ChallengeContentLoader(
      InMemoryContentSource(<String, String>{
        'assets/challenges/level_1/a.json': jsonEncode(_level()),
        'assets/challenges/level_1/b.json': jsonEncode(_level()),
      }),
    );

    final ContentLibrary library = await loader.load();

    expect(library.levels, isEmpty);
    expect(library.issues.single.message, contains('exactly one level JSON'));
  });

  test('one broken level does not hide healthy levels', () async {
    final ChallengeContentLoader loader = ChallengeContentLoader(
      InMemoryContentSource(<String, String>{
        'assets/challenges/level_1/level_1.json': jsonEncode(_level()),
        'assets/challenges/level_2/level_2.json': jsonEncode(
          _level(level: 2, schemaVersion: 99),
        ),
      }),
    );

    final ContentLibrary library = await loader.load();

    expect(library.levels.map((ChallengeLevel level) => level.number), <int>[
      1,
    ]);
    expect(library.issues, hasLength(1));
    expect(library.issues.single.level, 2);
  });

  test('the bundled Level 1 Color Code pack is valid', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final ContentLibrary library = await const ChallengeContentLoader(
      BundledContentSource(),
    ).load();

    expect(library.issues, isEmpty);
    final ChallengeLevel? level = library.level(1);
    expect(level, isNotNull);
    expect(level!.title, 'Color Code');
    expect(level.boxes, hasLength(6));

    expect(level.boxes.map((MysteryBox box) => box.id).toSet(), <String>{
      'mbox1',
      'mbox2',
      'mbox3',
      'mbox4',
      'mbox5',
      'mbox6',
    });
    for (final MysteryBox box in level.boxes) {
      expect(box.checks, isNotEmpty);

      expect(box.clue, isNotEmpty);
    }

    expect(level.box('mbox1')!.checks.first.property, 'color');
    expect(level.box('mbox2')!.checks.first.property, 'background-color');
    expect(level.box('mbox3')!.checks.first.property, 'color');
  });

  test('student-facing text never contains a hex color code', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final ContentLibrary library = await const ChallengeContentLoader(
      BundledContentSource(),
    ).load();

    final RegExp hex = RegExp(r'#[0-9a-fA-F]{3,8}\b');
    for (final ChallengeLevel level in library.levels) {
      for (final MysteryBox box in level.boxes) {
        for (final String text in <String>[
          box.brief,
          box.clue,
          ...box.instructions.map((SolveInstruction step) => step.text),
        ]) {
          expect(hex.hasMatch(text), isFalse, reason: '${box.title}: $text');
        }
      }
    }
  });

  test('every brief names the CSS method it requires', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final ContentLibrary library = await const ChallengeContentLoader(
      BundledContentSource(),
    ).load();

    for (final ChallengeLevel level in library.levels) {
      for (final MysteryBox box in level.boxes) {
        final String source = box.checks.first.source;
        final String method = switch (source) {
          'external' => 'External CSS',
          'internal' => 'Internal CSS',
          'inline' => 'Inline CSS',
          _ => '',
        };
        expect(box.brief, contains(method), reason: box.title);
      }
    }
  });
}
