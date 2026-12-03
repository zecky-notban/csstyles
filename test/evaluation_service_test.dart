import 'package:css_mystery_game/features/evaluation/presentation/widgets/evaluation_service.dart';
import 'package:flutter_test/flutter_test.dart';

CssPropertyCheck _check({
  String selector = '.card',
  String property = 'background-color',
  String expected = '#ff0000',
  int points = 100,
}) {
  return CssPropertyCheck(
    selector: selector,
    property: property,
    expected: expected,
    points: points,
  );
}

void main() {
  group('EvaluationService.evaluateChallenge', () {
    test('matches a class selector against the DOM', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hello</div>',
        css: '.card { background-color: #ff0000; }',
        checks: <CssPropertyCheck>[_check()],
      );

      expect(result.passed, isTrue);
      expect(result.requirements.single.passed, isTrue);
    });

    test('reads every declaration in a multi-property rule', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<p class="card">Hello</p>',
        css: '.card { color: #ffffff; background-color: #ff0000; padding: 8px; }',
        checks: <CssPropertyCheck>[
          _check(property: 'color', expected: '#ffffff', points: 50),
          _check(points: 50),
          _check(property: 'padding', expected: '8px', points: 50),
        ],
      );

      expect(
        result.requirements.map((RequirementResult r) => r.passed),
        everyElement(isTrue),
      );
      expect(result.totalScore, 3);
      expect(result.passed, isTrue);
    });

    test('fails when the declared value differs', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hello</div>',
        css: '.card { background-color: #00ff00; }',
        checks: <CssPropertyCheck>[_check()],
      );

      expect(result.passed, isFalse);
      expect(result.totalScore, 0);
      expect(result.requirements.single.passed, isFalse);
    });

    test('matches id selectors', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<h1 id="title">Hi</h1>',
        css: '#title { color: #123456; }',
        checks: <CssPropertyCheck>[
          _check(selector: '#title', property: 'color', expected: '#123456'),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('matches descendant selectors and inline styles', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card"><span class="label" style="font-weight: bold">x</span></div>',
        css: '.card .label { color: #abcdef; }',
        checks: <CssPropertyCheck>[
          _check(
            selector: '.card .label',
            property: 'color',
            expected: '#abcdef',
            points: 50,
          ),
          _check(
            selector: '.card .label',
            property: 'font-weight',
            expected: 'bold',
            points: 50,
          ),
        ],
      );

      expect(
        result.requirements.map((RequirementResult r) => r.passed),
        everyElement(isTrue),
      );
      expect(result.passed, isTrue);
    });

    test('below the passing score does not pass the challenge', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hello</div>',
        css: '.card { background-color: #ff0000; }',
        checks: <CssPropertyCheck>[
          _check(points: 50),
          _check(
            selector: '#missing',
            property: 'color',
            expected: '#000000',
            points: 50,
          ),
        ],
        passingScore: 100,
      );

      expect(result.totalScore, 1);
      expect(result.requirements.last.passed, isFalse);
      expect(result.passed, isFalse);
    });

    test('accepts a color name where the expected value is a hex', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { background-color: red; }',
        checks: <CssPropertyCheck>[
          _check(property: 'background-color', expected: '#ff0000'),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('accepts hex and rgb() where expected is a color name', () async {
      for (final String value in <String>[
        '#FF0000',
        '#f00',
        'rgb(255, 0, 0)',
      ]) {
        final EvaluationResult result =
            await EvaluationService.evaluateChallenge(
              html: '<div class="card">Hi</div>',
              css: '.card { background-color: $value; }',
              checks: <CssPropertyCheck>[
                _check(property: 'background-color', expected: 'red'),
              ],
            );
        expect(result.passed, isTrue, reason: value);
      }
    });

    test('does not accept a different color word', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { background-color: blue; }',
        checks: <CssPropertyCheck>[
          _check(property: 'background-color', expected: 'red'),
        ],
      );

      expect(result.passed, isFalse);
    });

    test('flags a hex color as usedHex', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { background-color: #ff0000; }',
        checks: <CssPropertyCheck>[
          _check(property: 'background-color', expected: 'red'),
        ],
      );

      expect(result.passed, isTrue);
      expect(result.usedHex, isTrue);
    });

    test('a color name is not counted as hex', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { background-color: red; }',
        checks: <CssPropertyCheck>[
          _check(property: 'background-color', expected: '#ff0000'),
        ],
      );

      expect(result.passed, isTrue);
      expect(result.usedHex, isFalse);
    });

    test('a more specific selector wins over a later class rule', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div id="hero" class="card">Hi</div>',
        css: '''
          #hero { background-color: red; }
          .card { background-color: blue; }
        ''',
        checks: <CssPropertyCheck>[
          _check(
            selector: '#hero',
            property: 'background-color',
            expected: 'red',
          ),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('!important beats a more specific selector', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div id="hero" class="card">Hi</div>',
        css: '''
          .card { background-color: blue !important; }
          #hero { background-color: red; }
        ''',
        checks: <CssPropertyCheck>[
          _check(
            selector: '#hero',
            property: 'background-color',
            expected: 'blue',
          ),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('the losing declaration does not satisfy the check', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div id="hero" class="card">Hi</div>',
        css: '''
          #hero { background-color: red; }
          .card { background-color: blue; }
        ''',
        checks: <CssPropertyCheck>[
          _check(
            selector: '#hero',
            property: 'background-color',
            expected: 'blue',
          ),
        ],
      );

      expect(result.passed, isFalse);
    });

    test('treats bold and 700 as the same font weight', () async {
      for (final String value in <String>['bold', '700']) {
        final EvaluationResult result =
            await EvaluationService.evaluateChallenge(
              html: '<p class="lead">Hi</p>',
              css: '.lead { font-weight: $value; }',
              checks: <CssPropertyCheck>[
                _check(
                  selector: '.lead',
                  property: 'font-weight',
                  expected: '700',
                ),
              ],
            );
        expect(result.passed, isTrue, reason: value);
      }
    });

    test('normal and 400 are the same font weight', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<p class="lead">Hi</p>',
        css: '.lead { font-weight: 400; }',
        checks: <CssPropertyCheck>[
          _check(
            selector: '.lead',
            property: 'font-weight',
            expected: 'normal',
          ),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('accepts a large radius anywhere a pill is expected', () async {
      for (final String value in <String>['999px', '9999px', '50px', '50%']) {
        final EvaluationResult result =
            await EvaluationService.evaluateChallenge(
              html: '<span class="badge">New</span>',
              css: '.badge { border-radius: $value; }',
              checks: <CssPropertyCheck>[
                _check(
                  selector: '.badge',
                  property: 'border-radius',
                  expected: '999px',
                ),
              ],
            );
        expect(result.passed, isTrue, reason: value);
      }
    });

    test('a small radius is not a pill', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<span class="badge">New</span>',
        css: '.badge { border-radius: 12px; }',
        checks: <CssPropertyCheck>[
          _check(
            selector: '.badge',
            property: 'border-radius',
            expected: '999px',
          ),
        ],
      );

      expect(result.passed, isFalse);
    });

    test('expands the radius shorthand across all corners', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { border-radius: 24px 24px 24px 24px; }',
        checks: <CssPropertyCheck>[
          _check(
            selector: '.card',
            property: 'border-radius',
            expected: '24px',
          ),
        ],
      );

      expect(result.passed, isTrue);
    });

    test('rejects a shorthand where one corner has the wrong radius', () async {
      final EvaluationResult result = await EvaluationService.evaluateChallenge(
        html: '<div class="card">Hi</div>',
        css: '.card { border-radius: 24px 24px 4px 24px; }',
        checks: <CssPropertyCheck>[
          _check(
            selector: '.card',
            property: 'border-radius',
            expected: '24px',
          ),
        ],
      );

      expect(result.passed, isFalse);
    });
  });
}
