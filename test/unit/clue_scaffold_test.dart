import 'dart:convert';
import 'dart:io';

import 'package:css_mystery_game/features/code_editor/domain/clue_scaffold.dart';
import 'package:css_mystery_game/features/content/domain/challenge_content.dart';
import 'package:flutter_test/flutter_test.dart';

StyleCheck _check(
  String property, {
  String selector = '#target',
  String source = 'external',
}) {
  return StyleCheck(
    id: '$selector-$property',
    label: '$property on $selector',
    selector: selector,
    property: property,
    expected: 'x',
    points: 1,
    source: source,
  );
}

void main() {
  group('unique properties', () {
    test('keeps check order and removes duplicates', () {
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', selector: '#one'),
        _check('background-color'),
        _check('color', selector: '#two'),
      ];

      expect(ClueScaffold.uniqueProperties(checks), <String>[
        'color',
        'background-color',
      ]);
    });

    test('normalizes property names', () {
      expect(
        ClueScaffold.uniqueProperties(<StyleCheck>[_check(' Color ')]),
        <String>['color'],
      );
    });
  });

  group('external CSS', () {
    test('adds the property inside the target rule', () {
      const String css = '#badge {\n  font-weight: 700;\n}';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[_check('color')],
      );

      expect(edit.added, isTrue);
      expect(edit.css, '$css\n#target {\n  color: ;\n}');
      expect(edit.html, isEmpty);
    });

    test('adds one property per clue and never overwrites code', () {
      const String css = 'body { margin: 0; }';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color'),
        _check('background-color'),
      ];

      final ClueEdit first = ClueScaffold.addProperty(
        html: '',
        css: css,
        property: 'color',
        checks: checks,
      );
      final ClueEdit second = ClueScaffold.addProperty(
        html: '',
        css: first.css,
        property: 'background-color',
        checks: checks,
      );

      expect(
        second.css,
        '$css\n'
        '#target {\n'
        '  color: ;\n'
        '  background-color: ;\n'
        '}',
      );
    });

    test('skips a property that is already present on the target', () {
      const String css = '#target {\n  color: red;\n}';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[_check('color')],
      );

      expect(edit.added, isFalse);
      expect(edit.css, css);
    });

    test('starter CSS on unrelated selectors does not block the clue', () {
      const String css = '.note {\n  color: #a52a2a;\n}';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[_check('color', selector: '#badge')],
      );

      expect(edit.added, isTrue);
      expect(edit.css, '$css\n#badge {\n  color: ;\n}');
    });

    test('a bought bare line is never duplicated', () {
      const String css = '.note {\n  color: #a52a2a;\n}\ncolor:';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[_check('color', selector: '#badge')],
      );

      expect(edit.added, isFalse);
      expect(edit.css, css);
    });

    test('does not confuse a longer property with a prefix', () {
      const String css = '#target {\n  background-color: red;\n}';

      expect(
        ClueScaffold.propertyPresent(
          html: '',
          css: css,
          property: 'color',
          checks: <StyleCheck>[_check('color')],
        ),
        isFalse,
      );
    });

    test('offer skips properties already in the code', () {
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color'),
        _check('background-color'),
      ];

      final ClueOffer? offer = ClueScaffold.nextOffer(
        checks: checks,
        purchased: const <String>{},
        html: '',
        css: '#target {\n  color: red;\n}',
      );

      expect(offer, isNotNull);
      expect(offer!.property, 'background-color');
      expect(offer.step, 1);
      expect(offer.total, 2);
    });

    test('offer advances after a purchase and then ends', () {
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color'),
        _check('background-color'),
      ];

      final ClueOffer? second = ClueScaffold.nextOffer(
        checks: checks,
        purchased: const <String>{'color'},
        html: '',
        css: 'body { margin: 0; }\ncolor:',
      );

      expect(second, isNotNull);
      expect(second!.property, 'background-color');
      expect(second.step, 2);
      expect(second.total, 2);

      final ClueOffer? valueOffer = ClueScaffold.nextOffer(
        checks: checks,
        purchased: const <String>{'color', 'background-color'},
        html: '',
        css:
            'body { margin: 0; }\n'
            '#target {\n  color: ;\n  background-color: ;\n}',
      );
      expect(valueOffer, isNotNull);
      expect(valueOffer!.property, 'color');
      expect(valueOffer.isValue, isTrue);
      expect(valueOffer.step, 1);
      expect(valueOffer.total, 2);

      final ClueOffer? secondValue = ClueScaffold.nextOffer(
        checks: checks,
        purchased: const <String>{'color', 'background-color'},
        valued: const <String>{'color'},
        html: '',
        css: '#target {\n  color: red;\n  background-color: ;\n}',
      );
      expect(secondValue, isNotNull);
      expect(secondValue!.property, 'background-color');
      expect(secondValue.isValue, isTrue);
      expect(secondValue.step, 2);
      expect(secondValue.total, 2);

      final ClueOffer? none = ClueScaffold.nextOffer(
        checks: checks,
        purchased: const <String>{'color', 'background-color'},
        valued: const <String>{'color', 'background-color'},
        html: '',
        css:
            'body { margin: 0; }\n'
            '#target {\n  color: ;\n  background-color: ;\n}',
      );
      expect(none, isNull);
    });
  });

  group('example value clues', () {
    test('external: fills the scaffold in the target rule', () {
      const String css = '#target {\n  color: ;\n}';

      final ClueEdit edit = ClueScaffold.addValue(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[
          StyleCheck(
            id: 'c',
            label: 'color',
            selector: '#target',
            property: 'color',
            expected: 'red',
            points: 1,
            source: 'external',
          ),
        ],
      );

      expect(edit.added, isTrue);
      expect(edit.css, '#target {\n  color: red;\n}');
    });

    test('external: writes the color name for a hex expected value', () {
      const String css = '#target {\n  color: ;\n}';

      final ClueEdit edit = ClueScaffold.addValue(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[
          StyleCheck(
            id: 'c',
            label: 'color',
            selector: '#target',
            property: 'color',
            expected: '#ff0000',
            points: 1,
            source: 'external',
          ),
        ],
      );

      expect(edit.css, '#target {\n  color: red;\n}');
    });

    test('external: keeps a color name the student already wrote', () {
      const String css = '#target {\n  color: red;\n}';

      final ClueEdit edit = ClueScaffold.addValue(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[
          StyleCheck(
            id: 'c',
            label: 'color',
            selector: '#target',
            property: 'color',
            expected: '#ff0000',
            points: 1,
            source: 'external',
          ),
        ],
      );

      expect(edit.added, isFalse);
      expect(edit.css, css);
    });

    test('external: keeps a hex code the student already wrote', () {
      const String css = '#target {\n  color: #ff0000;\n}';

      final ClueEdit edit = ClueScaffold.addValue(
        html: '',
        css: css,
        property: 'color',
        checks: <StyleCheck>[
          StyleCheck(
            id: 'c',
            label: 'color',
            selector: '#target',
            property: 'color',
            expected: '#ff0000',
            points: 1,
            source: 'external',
          ),
        ],
      );

      expect(edit.added, isFalse);
      expect(edit.css, css);
    });

    test('external: creates the rule and fills the value', () {
      final ClueEdit edit = ClueScaffold.addValue(
        html: '',
        css: 'body { margin: 0; }',
        property: 'color',
        checks: <StyleCheck>[
          StyleCheck(
            id: 'c',
            label: 'color',
            selector: '#target',
            property: 'color',
            expected: 'red',
            points: 1,
            source: 'external',
          ),
        ],
      );

      expect(edit.added, isTrue);
      expect(edit.css, 'body { margin: 0; }\n#target {\n  color: red;\n}');
    });

    test('inline: fills the example value on every matching element', () {
      const String html =
          '<h1 id="main-title">Title</h1>\n<h2 id="sub-title">Sub</h2>';
      final List<StyleCheck> checks = <StyleCheck>[
        StyleCheck(
          id: 'a',
          label: 'a',
          selector: '#main-title',
          property: 'color',
          expected: 'yellow',
          points: 1,
          source: 'inline',
        ),
        StyleCheck(
          id: 'b',
          label: 'b',
          selector: '#sub-title',
          property: 'color',
          expected: 'yellow',
          points: 1,
          source: 'inline',
        ),
      ];

      final ClueEdit edit = ClueScaffold.addValue(
        html: html,
        css: '',
        property: 'color',
        checks: checks,
      );

      expect(edit.added, isTrue);
      expect(
        edit.html,
        contains('<h1 id="main-title" style="color: yellow;">'),
      );
      expect(edit.html, contains('<h2 id="sub-title" style="color: yellow;">'));
    });
  });

  group('mechanism clue', () {
    test('internal CSS offers the style block before any property', () {
      const String html = '<main>Hi</main>';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', source: 'internal'),
        _check('background-color', source: 'internal'),
      ];

      final ClueOffer? offer = ClueScaffold.nextOffer(
        html: html,
        css: '',
        purchased: const <String>{},
        checks: checks,
      );

      expect(offer, isNotNull);
      expect(offer!.isMechanism, isTrue);
      expect(offer.property, ClueScaffold.mechanismClue);
      expect(offer.step, 1);
      expect(offer.total, 3);

      final ClueEdit edit = ClueScaffold.addMechanism(
        html: html,
        css: '',
        checks: checks,
      );

      expect(edit.added, isTrue);
      expect(edit.html, '<main>Hi</main>\n<style>\n\n</style>');

      final ClueOffer? next = ClueScaffold.nextOffer(
        html: edit.html,
        css: '',
        purchased: const <String>{},
        checks: checks,
      );

      expect(next, isNotNull);
      expect(next!.isMechanism, isFalse);
      expect(next.property, 'color');
      expect(next.step, 2);
      expect(next.total, 3);
    });

    test('inline CSS offers the style attribute before any property', () {
      const String html = '<p class="note">Note</p>';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', selector: '.note', source: 'inline'),
      ];

      final ClueOffer? offer = ClueScaffold.nextOffer(
        html: html,
        css: '',
        purchased: const <String>{},
        checks: checks,
      );

      expect(offer, isNotNull);
      expect(offer!.isMechanism, isTrue);
      expect(offer.step, 1);
      expect(offer.total, 2);

      final ClueEdit edit = ClueScaffold.addMechanism(
        html: html,
        css: '',
        checks: checks,
      );

      expect(edit.added, isTrue);
      expect(edit.html, '<p class="note" style="">Note</p>');

      final ClueOffer? next = ClueScaffold.nextOffer(
        html: edit.html,
        css: '',
        purchased: const <String>{},
        checks: checks,
      );

      expect(next, isNotNull);
      expect(next!.isMechanism, isFalse);
      expect(next.property, 'color');
      expect(next.step, 2);
      expect(next.total, 2);
    });

    test('external CSS never needs a mechanism clue', () {
      final ClueOffer? offer = ClueScaffold.nextOffer(
        html: '<p id="target">Hi</p>',
        css: '',
        purchased: const <String>{},
        checks: <StyleCheck>[_check('color')],
      );

      expect(offer, isNotNull);
      expect(offer!.isMechanism, isFalse);
      expect(offer.step, 1);
      expect(offer.total, 1);
    });
  });

  group('internal CSS', () {
    test('adds an empty style block to a fragment', () {
      const String html = '<main>Hi</main>';

      expect(
        ClueScaffold.ensureInternalStyle(html),
        '<main>Hi</main>\n<style>\n\n</style>',
      );
    });

    test('adds an empty style block before the closing body tag', () {
      const String html = '<html><body><main>Hi</main></body></html>';

      expect(
        ClueScaffold.ensureInternalStyle(html),
        '<html><body><main>Hi</main>\n<style>\n\n</style>\n</body></html>',
      );
    });

    test('leaves an existing style block untouched', () {
      const String html = '<style>\np {\n  color: red;\n}\n</style>';

      expect(ClueScaffold.ensureInternalStyle(html), html);
    });

    test('appends bare property lines inside the style block', () {
      const String html = '<main>Hi</main>\n<style>\n\n</style>';
      final String starter = ClueScaffold.ensureInternalStyle(html);

      final ClueEdit first = ClueScaffold.addProperty(
        html: starter,
        css: '',
        property: 'color',
        checks: <StyleCheck>[_check('color', source: 'internal')],
      );
      final ClueEdit second = ClueScaffold.addProperty(
        html: first.html,
        css: '',
        property: 'background-color',
        checks: <StyleCheck>[
          _check('color', source: 'internal'),
          _check('background-color', source: 'internal'),
        ],
      );

      expect(first.html, contains('#target {\n  color: ;\n}'));
      expect(second.html, contains('color: ;'));
      expect(second.html, contains('background-color: ;'));
      expect(second.html, isNot(contains('color:;')));
    });

    test('creates a style block when the student deleted it', () {
      const String html = '<main>Hi</main>';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: '',
        property: 'color',
        checks: <StyleCheck>[_check('color', source: 'internal')],
      );

      expect(edit.added, isTrue);
      expect(edit.html, contains('<style>'));
      expect(edit.html, contains('#target {\n  color: ;\n}'));
    });
  });

  group('inline CSS', () {
    test('adds the bare property to every matching element', () {
      const String html =
          '<h1 id="main-title">Title</h1>\n<h2 id="sub-title">Sub</h2>';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', selector: '#main-title', source: 'inline'),
        _check('color', selector: '#sub-title', source: 'inline'),
      ];

      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: '',
        property: 'color',
        checks: checks,
      );

      expect(edit.added, isTrue);
      expect(edit.html, contains('<h1 id="main-title" style="color:">'));
      expect(edit.html, contains('<h2 id="sub-title" style="color:">'));
    });

    test('appends to an existing style attribute without overwriting it', () {
      const String html = '<p id="note" style="font-size: 14px;">Note</p>';

      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: '',
        property: 'color',
        checks: <StyleCheck>[
          _check('color', selector: '#note', source: 'inline'),
        ],
      );

      expect(
        edit.html,
        '<p id="note" style="font-size: 14px; color:">Note</p>',
      );
    });

    test('adds only to the elements still missing the property', () {
      const String html =
          '<p class="note" style="color: red">One</p>\n'
          '<p class="note">Two</p>';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', selector: '.note', source: 'inline'),
      ];

      expect(
        ClueScaffold.propertyPresent(
          html: html,
          css: '',
          property: 'color',
          checks: checks,
        ),
        isFalse,
      );

      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: '',
        property: 'color',
        checks: checks,
      );

      expect(edit.html, contains('<p class="note" style="color: red">One</p>'));
      expect(edit.html, contains('<p class="note" style="color:">Two</p>'));
    });

    test('is idempotent when every target already has the property', () {
      const String html = '<p class="note" style="color:">Note</p>';
      final List<StyleCheck> checks = <StyleCheck>[
        _check('color', selector: '.note', source: 'inline'),
      ];

      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: '',
        property: 'color',
        checks: checks,
      );

      expect(edit.added, isFalse);
      expect(edit.html, html);
    });
  });

  test('method comes from the first non-any check', () {
    expect(
      ClueScaffold.methodFor(<StyleCheck>[
        _check('color', source: 'any'),
        _check('background-color', source: 'inline'),
      ]),
      ClueMethod.inline,
    );
  });

  test('every bundled box can scaffold all of its unique properties', () {
    final List<File> files =
        Directory('assets/challenges')
            .listSync(recursive: true)
            .whereType<File>()
            .where((File file) => file.path.endsWith('.json'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));

    expect(files, isNotEmpty);

    for (final File file in files) {
      final Map<String, dynamic> level =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final List<dynamic> boxes = level['boxes'] as List<dynamic>;

      for (final dynamic rawBox in boxes) {
        final Map<String, dynamic> box = rawBox as Map<String, dynamic>;
        final List<StyleCheck> checks = <StyleCheck>[
          for (final dynamic rawCheck in box['checks'] as List<dynamic>)
            StyleCheck(
              id: (rawCheck as Map<String, dynamic>)['id'] as String,
              label: rawCheck['label'] as String,
              selector: rawCheck['selector'] as String,
              property: rawCheck['property'] as String,
              expected: rawCheck['expected'] as String,
              points: 1,
              source: rawCheck['source'] as String? ?? 'any',
            ),
        ];

        final List<String> properties = ClueScaffold.uniqueProperties(checks);
        expect(
          properties.length,
          inInclusiveRange(1, 2),
          reason: '${file.path} ${box['id']}',
        );

        String html = box['starterHtml'] as String;
        if (ClueScaffold.methodFor(checks) == ClueMethod.internal) {
          html = ClueScaffold.ensureInternalStyle(html);
        }
        String css = box['starterCss'] as String;

        for (final String property in properties) {
          final ClueEdit edit = ClueScaffold.addProperty(
            html: html,
            css: css,
            property: property,
            checks: checks,
          );
          expect(
            edit.added,
            isTrue,
            reason:
                '${file.path} ${box['id']} did not add $property '
                '(method ${ClueScaffold.methodFor(checks)})',
          );
          html = edit.html;
          css = edit.css;

          final ClueEdit again = ClueScaffold.addProperty(
            html: html,
            css: css,
            property: property,
            checks: checks,
          );
          expect(again.added, isFalse, reason: '${box['id']} $property');
        }

        for (final String property in properties) {
          expect(
            ClueScaffold.propertyPresent(
              html: html,
              css: css,
              property: property,
              checks: checks,
            ),
            isTrue,
            reason: '${box['id']} $property',
          );
        }
      }
    }
  });
}
