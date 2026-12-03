import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

class EvaluationResult {
  final int totalScore;

  final int maximumScore;

  final bool passed;

  final bool usedHex;

  final List<RequirementResult> requirements;

  EvaluationResult({
    required this.totalScore,
    required this.maximumScore,
    required this.passed,
    required this.requirements,
    this.usedHex = false,
  });

  factory EvaluationResult.fromJson(Map<String, dynamic> json) {
    final List<RequirementResult> reqs = <RequirementResult>[];
    final Object? raw = json['requirements'];
    if (raw is List) {
      for (final Object? entry in raw) {
        if (entry is Map<String, dynamic>) {
          reqs.add(RequirementResult.fromJson(entry));
        }
      }
    }
    return EvaluationResult(
      totalScore: json['total_score'] as int? ?? 0,
      maximumScore: json['maximum_score'] as int? ?? 100,
      passed: json['passed'] as bool? ?? false,
      usedHex: json['used_hex'] as bool? ?? false,
      requirements: reqs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'total_score': totalScore,
      'maximum_score': maximumScore,
      'passed': passed,
      'used_hex': usedHex,
      'requirements': requirements
          .map((RequirementResult r) => r.toJson())
          .toList(),
    };
  }
}

class RequirementResult {
  final String name;

  final bool passed;

  final int earnedPoints;

  RequirementResult({
    required this.name,
    required this.passed,
    required this.earnedPoints,
  });

  factory RequirementResult.fromJson(Map<String, dynamic> json) {
    return RequirementResult(
      name: json['name'] as String? ?? '',
      passed: json['passed'] as bool? ?? false,
      earnedPoints: json['earnedPoints'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'passed': passed, 'earnedPoints': earnedPoints};
  }
}

enum CssPropertyType {
  backgroundColor,
  color,
  fontFamily,
  fontSize,
  fontWeight,
  border,
  borderRadius,
  padding,
  margin,
  textAlign,
  flexDirection,
  display,
  width,
  height,
  minWidth,
  minHeight,
  maxWidth,
  maxHeight,
  opacity,
  borderStyle,
  borderWidth,
  borderColor,
  textTransform,
  letterSpacing,
  lineHeight,
}

class CssPropertyCheck {
  final String selector;

  final String property;

  final String expected;

  final int points;

  final CheckType checkType;

  final CssSource source;

  CssPropertyCheck({
    required this.selector,
    required this.property,
    required this.expected,
    this.points = 0,
    this.checkType = CheckType.exact,
    this.source = CssSource.any,
  });

  factory CssPropertyCheck.fromJson(Map<String, dynamic> json) {
    return CssPropertyCheck(
      selector: json['selector'] as String? ?? '',
      property: json['property'] as String? ?? '',
      expected: json['expected'] as String? ?? '',
      points: json['points'] as int? ?? 25,
      checkType: _checkTypeFromString(json['checkType'] as String? ?? 'exact'),
      source: _sourceFromString(json['source'] as String? ?? 'any'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'selector': selector,
      'property': property,
      'expected': expected,
      'points': points,
      'checkType': _checkTypeToString(checkType),
      'source': _sourceToString(source),
    };
  }

  static CssSource _sourceFromString(String source) {
    switch (source.trim().toLowerCase()) {
      case 'external':
        return CssSource.external;
      case 'internal':
        return CssSource.internal;
      case 'inline':
        return CssSource.inline;
      default:
        return CssSource.any;
    }
  }

  static String _sourceToString(CssSource source) {
    switch (source) {
      case CssSource.any:
        return 'any';
      case CssSource.external:
        return 'external';
      case CssSource.internal:
        return 'internal';
      case CssSource.inline:
        return 'inline';
    }
  }

  static CheckType _checkTypeFromString(String type) {
    switch (type) {
      case 'contains':
        return CheckType.contains;
      case 'prefix':
        return CheckType.prefix;
      case 'suffix':
        return CheckType.suffix;
      default:
        return CheckType.exact;
    }
  }

  static String _checkTypeToString(CheckType type) {
    switch (type) {
      case CheckType.exact:
        return 'exact';
      case CheckType.contains:
        return 'contains';
      case CheckType.prefix:
        return 'prefix';
      case CheckType.suffix:
        return 'suffix';
    }
  }
}

enum CheckType { exact, contains, prefix, suffix }

enum CssSource { any, external, internal, inline }

class _CssRule {
  _CssRule(this.selectors, this.declarations, this.source);

  final List<String> selectors;
  final Map<String, _Declaration> declarations;
  final CssSource source;
}

class _Declaration {
  const _Declaration(this.value, {this.important = false});

  final String value;
  final bool important;
}

class _CascadedValue {
  const _CascadedValue(
    this.value,
    this.important,
    this.specificity,
    this.order,
  );

  final String value;
  final bool important;
  final int specificity;
  final int order;

  /// CSS cascade order: importance, then specificity, then source order.
  bool outranks(_CascadedValue other) {
    if (important != other.important) {
      return important;
    }
    if (specificity != other.specificity) {
      return specificity > other.specificity;
    }
    return order > other.order;
  }
}

class _Length {
  const _Length(this.value, this.unit);

  final double value;
  final String unit;
}

class _CheckOutcome {
  const _CheckOutcome(this.passed, {this.usedHex = false});

  final bool passed;
  final bool usedHex;
}

class EvaluationService {
  static Future<EvaluationResult> evaluateChallenge({
    required String html,
    required String css,
    required List<CssPropertyCheck> checks,
    int passingScore = 70,
  }) async {
    final dom.Document document = _parseDocument(html);

    final List<_CssRule> externalRules = _parseRules(css, CssSource.external);
    final List<_CssRule> internalRules = _parseRules(
      _inlineStylesFromHtml(document),
      CssSource.internal,
    );

    final List<RequirementResult> requirementResults = <RequirementResult>[];
    bool usedHex = false;

    for (final CssPropertyCheck check in checks) {
      final _CheckOutcome outcome = _checkPasses(
        document,
        externalRules,
        internalRules,
        check,
      );
      usedHex = usedHex || outcome.usedHex;
      requirementResults.add(
        RequirementResult(
          name: '${check.property} on ${check.selector}',
          passed: outcome.passed,
          earnedPoints: outcome.passed ? 1 : 0,
        ),
      );
    }

    final bool passed =
        requirementResults.isNotEmpty &&
        requirementResults.every((RequirementResult r) => r.passed);

    return EvaluationResult(
      totalScore: requirementResults
          .where((RequirementResult r) => r.passed)
          .length,
      maximumScore: requirementResults.length,
      passed: passed,
      usedHex: usedHex,
      requirements: requirementResults,
    );
  }

  static dom.Document _parseDocument(String html) {
    final String trimmed = html.trim();
    if (trimmed.isEmpty) {
      return html_parser.parse('<html><body></body></html>');
    }
    if (RegExp(r'<html[\s>]', caseSensitive: false).hasMatch(trimmed)) {
      return html_parser.parse(trimmed);
    }

    return html_parser.parse('<html><body>$trimmed</body></html>');
  }

  static String _inlineStylesFromHtml(dom.Document document) {
    final List<dom.Element> styles = document.querySelectorAll('style');
    if (styles.isEmpty) {
      return '';
    }
    final StringBuffer buffer = StringBuffer();
    for (final dom.Element style in styles) {
      buffer.writeln(style.text);
    }
    return buffer.toString();
  }

  static List<_CssRule> _parseRules(String css, CssSource source) {
    final String withoutComments = css.replaceAll(
      RegExp(r'/\*[\s\S]*?\*/'),
      '',
    );
    final List<_CssRule> rules = <_CssRule>[];

    for (final RegExpMatch match in RegExp(
      r'([^{}]+)\{([^{}]*)\}',
    ).allMatches(withoutComments)) {
      final String selectorText = (match.group(1) ?? '').trim();
      final String body = (match.group(2) ?? '').trim();
      if (selectorText.isEmpty || body.isEmpty) {
        continue;
      }

      if (selectorText.startsWith('@') ||
          selectorText.startsWith('from') ||
          selectorText.startsWith('to') ||
          RegExp(r'^\d+%$').hasMatch(selectorText)) {
        continue;
      }

      final List<String> selectors = selectorText
          .split(',')
          .map((String selector) => selector.trim())
          .where((String selector) => selector.isNotEmpty)
          .toList();

      final Map<String, _Declaration> declarations = _parseDeclarations(body);
      if (selectors.isEmpty || declarations.isEmpty) {
        continue;
      }
      rules.add(_CssRule(selectors, declarations, source));
    }

    return rules;
  }

  static Map<String, _Declaration> _parseDeclarations(String body) {
    final Map<String, _Declaration> declarations = <String, _Declaration>{};
    for (final String part in body.split(';')) {
      final int separator = part.indexOf(':');
      if (separator <= 0) {
        continue;
      }
      final String property = part.substring(0, separator).trim().toLowerCase();
      final String rawValue = part.substring(separator + 1).trim();
      if (property.isEmpty || rawValue.isEmpty) {
        continue;
      }

      final bool important = RegExp(
        r'!\s*important\s*$',
        caseSensitive: false,
      ).hasMatch(rawValue);
      final String value = rawValue
          .replaceAll(RegExp(r'!\s*important\s*$', caseSensitive: false), '')
          .trim();
      if (value.isEmpty) {
        continue;
      }

      final _Declaration? existing = declarations[property];
      if (existing != null && existing.important && !important) {
        continue;
      }
      declarations[property] = _Declaration(value, important: important);
    }
    return declarations;
  }

  static _CheckOutcome _checkPasses(
    dom.Document document,
    List<_CssRule> externalRules,
    List<_CssRule> internalRules,
    CssPropertyCheck check,
  ) {
    final String property = check.property.trim().toLowerCase();
    if (property.isEmpty) {
      return const _CheckOutcome(false);
    }

    bool sourceMatches(CssSource found) =>
        check.source == CssSource.any || found == check.source;

    bool valueMatches(String actual) {
      if (_isColorProperty(property)) {
        return _colorValuesMatch(actual, check.expected, check.checkType);
      }
      if (property == 'font-weight' && check.checkType == CheckType.exact) {
        return _fontWeightValuesMatch(actual, check.expected);
      }
      if (property == 'border-radius' && check.checkType == CheckType.exact) {
        return _radiusValuesMatch(actual, check.expected);
      }
      return _valuesMatch(actual, check.expected, check.checkType);
    }

    bool hexUsed(String actual) =>
        _isColorProperty(property) && actual.trim().startsWith('#');

    final Map<String, List<dom.Element>> selectorCache =
        <String, List<dom.Element>>{};
    final List<dom.Element> matchedElements = _select(
      document,
      check.selector,
      selectorCache,
    );

    if (matchedElements.isNotEmpty) {
      for (final dom.Element element in matchedElements) {
        final Map<String, _CascadedValue> computed = <String, _CascadedValue>{};
        final Map<String, CssSource> sources = <String, CssSource>{};
        int order = 0;

        void applyRules(List<_CssRule> rules) {
          for (final _CssRule rule in rules) {
            for (final String selector in rule.selectors) {
              if (!_select(
                document,
                selector,
                selectorCache,
              ).contains(element)) {
                continue;
              }

              final int specificity = _specificity(selector);
              rule.declarations.forEach((String key, _Declaration decl) {
                order += 1;
                final _CascadedValue candidate = _CascadedValue(
                  decl.value,
                  decl.important,
                  specificity,
                  order,
                );
                final _CascadedValue? existing = computed[key];
                if (existing == null || candidate.outranks(existing)) {
                  computed[key] = candidate;
                  sources[key] = rule.source;
                }
              });
            }
          }
        }

        // External rules load first, then internal, then inline styles, which
        // mirrors the source order used by the document.
        applyRules(externalRules);
        applyRules(internalRules);
        _parseDeclarations(element.attributes['style'] ?? '')
            .forEach((String key, _Declaration decl) {
              order += 1;
              final _CascadedValue candidate = _CascadedValue(
                decl.value,
                decl.important,
                1 << 20,
                order,
              );
              final _CascadedValue? existing = computed[key];
              if (existing == null || candidate.outranks(existing)) {
                computed[key] = candidate;
                sources[key] = CssSource.inline;
              }
            });

        final String? actual = computed[property]?.value;
        if (actual != null &&
            valueMatches(actual) &&
            sourceMatches(sources[property] ?? CssSource.any)) {
          return _CheckOutcome(true, usedHex: hexUsed(actual));
        }
      }
      return const _CheckOutcome(false);
    }

    _CascadedValue? winner;
    CssSource winnerSource = CssSource.any;
    int order = 0;
    for (final _CssRule rule in <_CssRule>[
      ...externalRules,
      ...internalRules,
    ]) {
      for (final String selector in rule.selectors) {
        if (_normalizeSelector(selector) !=
            _normalizeSelector(check.selector)) {
          continue;
        }
        final _Declaration? declaration = rule.declarations[property];
        if (declaration == null) {
          continue;
        }
        order += 1;
        final _CascadedValue candidate = _CascadedValue(
          declaration.value,
          declaration.important,
          _specificity(selector),
          order,
        );
        final _CascadedValue? existing = winner;
        if (existing == null || candidate.outranks(existing)) {
          winner = candidate;
          winnerSource = rule.source;
        }
      }
    }

    if (winner != null &&
        valueMatches(winner.value) &&
        sourceMatches(winnerSource)) {
      return _CheckOutcome(true, usedHex: hexUsed(winner.value));
    }

    return const _CheckOutcome(false);
  }

  static int _specificity(String selector) {
    final int ids = RegExp(r'#[\w-]+').allMatches(selector).length;
    int classesAndAttributes =
        RegExp(r'\.[\w-]+').allMatches(selector).length +
        RegExp(r'\[[^\]]*\]').allMatches(selector).length;
    int elements = RegExp(r'::[\w-]+').allMatches(selector).length;

    String rest = selector
        .replaceAll(RegExp(r'#[\w-]+'), ' ')
        .replaceAll(RegExp(r'\.[\w-]+'), ' ')
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'::[\w-]+'), ' ');

    classesAndAttributes += RegExp(r'(?<!:):(?!:)[\w-]+(?:\([^)]*\))?')
        .allMatches(rest)
        .length;
    rest = rest.replaceAll(RegExp(r'(?<!:):(?!:)[\w-]+(?:\([^)]*\))?'), ' ');
    elements += RegExp(r'(^|[\s>+~])([a-zA-Z][\w-]*)').allMatches(rest).length;

    return ids * 10000 + classesAndAttributes * 100 + elements;
  }

  static List<dom.Element> _select(
    dom.Document document,
    String selector,
    Map<String, List<dom.Element>> cache,
  ) {
    final String trimmed = selector.trim();
    if (trimmed.isEmpty) {
      return const <dom.Element>[];
    }
    return cache.putIfAbsent(trimmed, () {
      try {
        return document.querySelectorAll(trimmed);
      } catch (_) {
        return const <dom.Element>[];
      }
    });
  }

  static String _normalizeSelector(String selector) =>
      selector.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

  static bool _valuesMatch(
    String actual,
    String expected,
    CheckType checkType,
  ) {
    final String normalizedActual = _normalizeValue(actual);
    final String normalizedExpected = _normalizeValue(expected);

    switch (checkType) {
      case CheckType.exact:
        return normalizedActual == normalizedExpected;
      case CheckType.contains:
        return normalizedActual.contains(normalizedExpected);
      case CheckType.prefix:
        return normalizedActual.startsWith(normalizedExpected);
      case CheckType.suffix:
        return normalizedActual.endsWith(normalizedExpected);
    }
  }

  static String _normalizeValue(String value) {
    return value
        .trim()
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('"', '')
        .replaceAll("'", '')
        .toLowerCase();
  }

  static const Map<String, int> _fontWeightKeywords = <String, int>{
    'normal': 400,
    'bold': 700,
  };

  /// Treats `bold` and `700` as the same weight, which is what students see.
  static bool _fontWeightValuesMatch(String actual, String expected) {
    final int? a = _parseFontWeight(actual);
    final int? e = _parseFontWeight(expected);
    if (a != null && e != null) {
      return a == e;
    }
    return _valuesMatch(actual, expected, CheckType.exact);
  }

  static int? _parseFontWeight(String raw) {
    final String value = raw.trim().toLowerCase();
    final int? keyword = _fontWeightKeywords[value];
    if (keyword != null) {
      return keyword;
    }
    final int? numeric = int.tryParse(value);
    if (numeric != null && numeric.toString() == value) {
      return numeric;
    }
    return null;
  }

  /// Accepts any corner radius large enough to read as a pill where the
  /// expected answer asks for a pill (for example `999px`).
  static bool _radiusValuesMatch(String actual, String expected) {
    final List<_Length>? a = _parseRadius(actual);
    final List<_Length>? e = _parseRadius(expected);
    if (a == null || e == null) {
      return _valuesMatch(actual, expected, CheckType.exact);
    }
    for (int i = 0; i < 4; i += 1) {
      if (!_radiiEquivalent(a[i], e[i])) {
        return false;
      }
    }
    return true;
  }

  static bool _radiiEquivalent(_Length actual, _Length expected) {
    final bool actualPill = _isPillRadius(actual);
    final bool expectedPill = _isPillRadius(expected);
    if (expectedPill) {
      return actualPill;
    }
    if (_isZero(actual) && _isZero(expected)) {
      return true;
    }
    if (actual.unit != expected.unit) {
      return false;
    }
    return (actual.value - expected.value).abs() < 0.01;
  }

  static bool _isPillRadius(_Length length) {
    if (length.unit == 'px') {
      return length.value >= 50;
    }
    if (length.unit == '%') {
      return length.value >= 50;
    }
    return false;
  }

  static bool _isZero(_Length length) => length.value.abs() < 0.01;

  static List<_Length>? _parseRadius(String raw) {
    final String value = raw.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }
    final List<String> tokens = value
        .replaceAll('/', ' ')
        .split(RegExp(r'\s+'))
        .where((String token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty || tokens.length > 4) {
      return null;
    }

    final List<_Length> parsed = <_Length>[];
    for (final String token in tokens) {
      final _Length? length = _parseLength(token);
      if (length == null) {
        return null;
      }
      parsed.add(length);
    }

    // Expand the CSS shorthand to all four corners.
    return switch (parsed.length) {
      1 => <_Length>[parsed[0], parsed[0], parsed[0], parsed[0]],
      2 => <_Length>[parsed[0], parsed[1], parsed[0], parsed[1]],
      3 => <_Length>[parsed[0], parsed[1], parsed[2], parsed[1]],
      _ => parsed,
    };
  }

  static _Length? _parseLength(String token) {
    final RegExpMatch? match = RegExp(r'^(\d+(?:\.\d+)?|\.\d+)(px|%|em|rem)?$')
        .firstMatch(token);
    if (match == null) {
      return null;
    }
    final double? number = double.tryParse(match.group(1)!);
    if (number == null) {
      return null;
    }
    return _Length(number, match.group(2) ?? '');
  }

  static bool _isColorProperty(String property) =>
      property == 'color' || property.endsWith('-color');

  static bool _colorValuesMatch(
    String actual,
    String expected,
    CheckType checkType,
  ) {
    final String? a = _parseColor(actual);
    final String? e = _parseColor(expected);
    if (a != null && e != null) {
      return a == e;
    }
    return _valuesMatch(actual, expected, checkType);
  }

  static String? _parseColor(String raw) {
    final String value = raw.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }

    if (value.startsWith('#')) {
      final String hex = value.substring(1);
      final bool allHex = hex.isNotEmpty && hex.split('').every(_isHexDigit);
      if (!allHex) {
        return null;
      }
      if (hex.length == 3) {
        return '#${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
      }
      if (hex.length == 6) {
        return '#$hex';
      }
      if (hex.length == 8) {
        return '#${hex.substring(0, 6)}';
      }
      return null;
    }

    final RegExpMatch? match = RegExp(
      r'^rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})(?:\s*,\s*[\d.]+)?\s*\)$',
    ).firstMatch(value);
    if (match != null) {
      final int r = int.parse(match.group(1)!);
      final int g = int.parse(match.group(2)!);
      final int b = int.parse(match.group(3)!);
      if (r <= 255 && g <= 255 && b <= 255) {
        return _hexString(r, g, b);
      }
      return null;
    }

    final int? named = _namedColors[value];
    if (named != null) {
      return _hexString(
        (named >> 16) & 0xff,
        (named >> 8) & 0xff,
        named & 0xff,
      );
    }
    return null;
  }

  static bool _isHexDigit(String char) => RegExp(r'^[0-9a-f]$').hasMatch(char);

  static String _hexString(int r, int g, int b) =>
      '#${r.toRadixString(16).padLeft(2, '0')}'
      '${g.toRadixString(16).padLeft(2, '0')}'
      '${b.toRadixString(16).padLeft(2, '0')}';

  static const Map<String, int> _namedColors = <String, int>{
    'aliceblue': 0xf0f8ff,
    'antiquewhite': 0xfaebd7,
    'aqua': 0x00ffff,
    'aquamarine': 0x7fffd4,
    'azure': 0xf0ffff,
    'beige': 0xf5f5dc,
    'bisque': 0xffe4c4,
    'black': 0x000000,
    'blanchedalmond': 0xffebcd,
    'blue': 0x0000ff,
    'blueviolet': 0x8a2be2,
    'brown': 0xa52a2a,
    'burlywood': 0xdeb887,
    'cadetblue': 0x5f9ea0,
    'chartreuse': 0x7fff00,
    'chocolate': 0xd2691e,
    'coral': 0xff7f50,
    'cornflowerblue': 0x6495ed,
    'cornsilk': 0xfff8dc,
    'crimson': 0xdc143c,
    'cyan': 0x00ffff,
    'darkblue': 0x00008b,
    'darkcyan': 0x008b8b,
    'darkgoldenrod': 0xb8860b,
    'darkgray': 0xa9a9a9,
    'darkgreen': 0x006400,
    'darkgrey': 0xa9a9a9,
    'darkkhaki': 0xbdb76b,
    'darkmagenta': 0x8b008b,
    'darkolivegreen': 0x556b2f,
    'darkorange': 0xff8c00,
    'darkorchid': 0x9932cc,
    'darkred': 0x8b0000,
    'darksalmon': 0xe9967a,
    'darkseagreen': 0x8fbc8f,
    'darkslateblue': 0x483d8b,
    'darkslategray': 0x2f4f4f,
    'darkslategrey': 0x2f4f4f,
    'darkturquoise': 0x00ced1,
    'darkviolet': 0x9400d3,
    'deeppink': 0xff1493,
    'deepskyblue': 0x00bfff,
    'dimgray': 0x696969,
    'dimgrey': 0x696969,
    'dodgerblue': 0x1e90ff,
    'firebrick': 0xb22222,
    'floralwhite': 0xfffaf0,
    'forestgreen': 0x228b22,
    'fuchsia': 0xff00ff,
    'gainsboro': 0xdcdcdc,
    'ghostwhite': 0xf8f8ff,
    'gold': 0xffd700,
    'goldenrod': 0xdaa520,
    'gray': 0x808080,
    'green': 0x008000,
    'greenyellow': 0xadff2f,
    'grey': 0x808080,
    'honeydew': 0xf0fff0,
    'hotpink': 0xff69b4,
    'indianred': 0xcd5c5c,
    'indigo': 0x4b0082,
    'ivory': 0xfffff0,
    'khaki': 0xf0e68c,
    'lavender': 0xe6e6fa,
    'lavenderblush': 0xfff0f5,
    'lawngreen': 0x7cfc00,
    'lemonchiffon': 0xfffacd,
    'lightblue': 0xadd8e6,
    'lightcoral': 0xf08080,
    'lightcyan': 0xe0ffff,
    'lightgoldenrodyellow': 0xfafad2,
    'lightgray': 0xd3d3d3,
    'lightgreen': 0x90ee90,
    'lightgrey': 0xd3d3d3,
    'lightpink': 0xffb6c1,
    'lightsalmon': 0xffa07a,
    'lightseagreen': 0x20b2aa,
    'lightskyblue': 0x87cefa,
    'lightslategray': 0x778899,
    'lightslategrey': 0x778899,
    'lightsteelblue': 0xb0c4de,
    'lightyellow': 0xffffe0,
    'lime': 0x00ff00,
    'limegreen': 0x32cd32,
    'linen': 0xfaf0e6,
    'magenta': 0xff00ff,
    'maroon': 0x800000,
    'mediumaquamarine': 0x66cdaa,
    'mediumblue': 0x0000cd,
    'mediumorchid': 0xba55d3,
    'mediumpurple': 0x9370db,
    'mediumseagreen': 0x3cb371,
    'mediumslateblue': 0x7b68ee,
    'mediumspringgreen': 0x00fa9a,
    'mediumturquoise': 0x48d1cc,
    'mediumvioletred': 0xc71585,
    'midnightblue': 0x191970,
    'mintcream': 0xf5fffa,
    'mistyrose': 0xffe4e1,
    'moccasin': 0xffe4b5,
    'navajowhite': 0xffdead,
    'navy': 0x000080,
    'oldlace': 0xfdf5e6,
    'olive': 0x808000,
    'olivedrab': 0x6b8e23,
    'orange': 0xffa500,
    'orangered': 0xff4500,
    'orchid': 0xda70d6,
    'palegoldenrod': 0xeee8aa,
    'palegreen': 0x98fb98,
    'paleturquoise': 0xafeeee,
    'palevioletred': 0xdb7093,
    'papayawhip': 0xffefd5,
    'peachpuff': 0xffdab9,
    'peru': 0xcd853f,
    'pink': 0xffc0cb,
    'plum': 0xdda0dd,
    'powderblue': 0xb0e0e6,
    'purple': 0x800080,
    'rebeccapurple': 0x663399,
    'red': 0xff0000,
    'rosybrown': 0xbc8f8f,
    'royalblue': 0x4169e1,
    'saddlebrown': 0x8b4513,
    'salmon': 0xfa8072,
    'sandybrown': 0xf4a460,
    'seagreen': 0x2e8b57,
    'seashell': 0xfff5ee,
    'sienna': 0xa0522d,
    'silver': 0xc0c0c0,
    'skyblue': 0x87ceeb,
    'slateblue': 0x6a5acd,
    'slategray': 0x708090,
    'slategrey': 0x708090,
    'snow': 0xfffafa,
    'springgreen': 0x00ff7f,
    'steelblue': 0x4682b4,
    'tan': 0xd2b48c,
    'teal': 0x008080,
    'thistle': 0xd8bfd8,
    'tomato': 0xff6347,
    'turquoise': 0x40e0d0,
    'violet': 0xee82ee,
    'wheat': 0xf5deb3,
    'white': 0xffffff,
    'whitesmoke': 0xf5f5f5,
    'yellow': 0xffff00,
    'yellowgreen': 0x9acd32,
  };
}
