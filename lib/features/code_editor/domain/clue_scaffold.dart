import '../../content/domain/challenge_content.dart';

/// Where a challenge expects the student to write CSS.
enum ClueMethod { external, internal, inline, any }

/// A single clue that can be bought for a box.
///
/// [step] is the next clue number for the current stage, and [total] is the
/// maximum number of clues in that stage: one per unique CSS property tested
/// by the checks. Value clues are numbered separately.
class ClueOffer {
  const ClueOffer({
    required this.property,
    required this.step,
    required this.total,
    this.isValue = false,
    this.isMechanism = false,
  });

  final String property;
  final int step;
  final int total;

  /// True when every tested property is already in the code and this clue
  /// fills in an example value instead of adding a bare property.
  final bool isValue;

  /// True when this clue adds the CSS method's wiring (a `<style>` block or a
  /// `style=""` attribute) instead of a property.
  final bool isMechanism;
}

/// Result of inserting a clue scaffold into the student's code.
class ClueEdit {
  const ClueEdit({required this.html, required this.css, required this.added});

  final String html;
  final String css;

  /// Whether the code changed. False means the property was already present.
  final bool added;
}

/// Inserts bare CSS property scaffolds without touching existing student code.
///
/// The scaffold is deliberately minimal: `color:` (property name and colon
/// only). Students still have to add the value, selector, or both.
abstract final class ClueScaffold {
  /// Reserved clue key for the clue that adds the CSS method's wiring.
  /// It is stored like a property clue so a bought mechanism is not offered
  /// again.
  static const String mechanismClue = '@mechanism';

  /// Hex values used by the bundled challenges, written out as CSS color
  /// names so a bought clue never hands the student a hex code.
  static const Map<String, String> _colorNames = <String, String>{
    '#000000': 'black',
    '#000080': 'navy',
    '#0000ff': 'blue',
    '#008000': 'green',
    '#a52a2a': 'brown',
    '#ff0000': 'red',
    '#ffa500': 'orange',
    '#ffff00': 'yellow',
    '#ffffff': 'white',
  };

  static String normalizeProperty(String property) =>
      property.trim().toLowerCase();

  static bool _isColorProperty(String property) =>
      property == 'color' || property.endsWith('-color');

  /// The example value a clue writes for [property].
  ///
  /// Colors are written as a name (`red`), never as a hex code, so the clue
  /// matches what a beginner would type.
  static String exampleValue(String property, String expected) {
    final String value = expected.trim();
    if (!_isColorProperty(normalizeProperty(property))) {
      return value;
    }
    return _colorNames[value.toLowerCase()] ?? value;
  }

  /// True when [current] already means the same thing as [expected], including
  /// a color name matching its hex code (`red` == `#ff0000`).
  static bool sameValue(String current, String expected) {
    String key(String value) {
      final String lower = value.trim().toLowerCase();
      return _colorNames[lower] ?? lower;
    }

    return key(current) == key(expected);
  }

  /// Unique properties in check order, lower-cased.
  static List<String> uniqueProperties(Iterable<StyleCheck> checks) {
    final List<String> properties = <String>[];
    for (final StyleCheck check in checks) {
      final String property = normalizeProperty(check.property);
      if (property.isNotEmpty && !properties.contains(property)) {
        properties.add(property);
      }
    }
    return properties;
  }

  static ClueMethod methodFor(Iterable<StyleCheck> checks) {
    for (final StyleCheck check in checks) {
      switch (check.source.trim().toLowerCase()) {
        case 'external':
          return ClueMethod.external;
        case 'internal':
          return ClueMethod.internal;
        case 'inline':
          return ClueMethod.inline;
      }
    }
    return ClueMethod.any;
  }

  /// True when the challenge's CSS method still needs its wiring: a `<style>`
  /// block for internal CSS, or a `style=""` attribute on the target elements
  /// for inline CSS.
  static bool needsMechanism({
    required String html,
    required List<StyleCheck> checks,
  }) {
    switch (methodFor(checks)) {
      case ClueMethod.internal:
        return !RegExp(r'<style\b', caseSensitive: false).hasMatch(html);
      case ClueMethod.inline:
        final Set<String> selectors = _allSelectors(checks);
        if (selectors.isEmpty) {
          return false;
        }
        return _openingTags(html)
            .where((_OpeningTag tag) => _matchesAny(tag, selectors))
            .any(
              (_OpeningTag tag) =>
                  _styleAttribute.firstMatch(tag.attributes) == null,
            );
      case ClueMethod.external:
      case ClueMethod.any:
        return false;
    }
  }

  /// Adds the wiring the clue's CSS method needs, without a property.
  ///
  /// Internal CSS gets an empty `<style></style>` block; inline CSS gets an
  /// empty `style=""` attribute on every target element that has none.
  static ClueEdit addMechanism({
    required String html,
    required String css,
    required List<StyleCheck> checks,
  }) {
    switch (methodFor(checks)) {
      case ClueMethod.internal:
        final String next = ensureInternalStyle(html);
        return ClueEdit(html: next, css: css, added: next != html);
      case ClueMethod.inline:
        final Set<String> selectors = _allSelectors(checks);
        if (selectors.isEmpty) {
          return ClueEdit(html: html, css: css, added: false);
        }
        final StringBuffer buffer = StringBuffer();
        int cursor = 0;
        bool changed = false;
        for (final _OpeningTag tag in _openingTags(html)) {
          if (!_matchesAny(tag, selectors) ||
              _styleAttribute.hasMatch(tag.attributes)) {
            continue;
          }
          buffer.write(html.substring(cursor, tag.start));
          buffer.write('<${tag.rawName}${tag.attributes} style="">');
          cursor = tag.end;
          changed = true;
        }
        if (!changed) {
          return ClueEdit(html: html, css: css, added: false);
        }
        buffer.write(html.substring(cursor));
        return ClueEdit(html: buffer.toString(), css: css, added: true);
      case ClueMethod.external:
      case ClueMethod.any:
        return ClueEdit(html: html, css: css, added: false);
    }
  }

  /// The next clue the student can buy, or null when every missing property is
  /// already in the code.
  static ClueOffer? nextOffer({
    required List<StyleCheck> checks,
    required Set<String> purchased,
    Set<String> valued = const <String>{},
    required String html,
    required String css,
  }) {
    final List<String> properties = uniqueProperties(checks);
    final Set<String> owned = <String>{
      for (final String property in purchased) normalizeProperty(property),
    };
    final Set<String> filled = <String>{
      for (final String property in valued) normalizeProperty(property),
    };
    final int alreadyOwned = properties
        .where((String property) => owned.contains(property))
        .length;
    final ClueMethod method = methodFor(checks);
    final bool hasMechanismStage =
        method == ClueMethod.internal || method == ClueMethod.inline;
    final int total = properties.length + (hasMechanismStage ? 1 : 0);

    // Stage 0: give the CSS method its wiring before any property, so a
    // student who has not written a <style> block or a style="" attribute
    // yet is not left guessing where the property goes.
    if (needsMechanism(html: html, checks: checks)) {
      return ClueOffer(
        property: mechanismClue,
        step: 1,
        total: total,
        isMechanism: true,
      );
    }

    // Stage 1: add every tested property once, in the right selector.
    for (final String property in properties) {
      if (owned.contains(property)) {
        continue;
      }
      if (propertyPresent(
        html: html,
        css: css,
        property: property,
        checks: checks,
      )) {
        continue;
      }
      return ClueOffer(
        property: property,
        step: alreadyOwned + (hasMechanismStage ? 2 : 1),
        total: total,
      );
    }

    // Stage 2: once every property is in the code, offer the example value.
    // The step counts value clues already owned, so it never passes the total.
    int valuedOwned = 0;
    for (final String property in properties) {
      final bool present = propertyPresent(
        html: html,
        css: css,
        property: property,
        checks: checks,
      );
      if (filled.contains(property)) {
        if (present) {
          valuedOwned += 1;
        }
        continue;
      }
      if (!present) {
        continue;
      }
      return ClueOffer(
        property: property,
        step: valuedOwned + 1,
        total: properties.length,
        isValue: true,
      );
    }
    return null;
  }

  static bool propertyPresent({
    required String html,
    required String css,
    required String property,
    required List<StyleCheck> checks,
  }) {
    final String normalized = normalizeProperty(property);
    if (normalized.isEmpty) {
      return true;
    }

    final Set<String> selectors = _selectorsFor(checks, normalized);
    final ClueMethod method = methodFor(checks);
    final bool inCss =
        _externalPropertyPresent(css, selectors, normalized) ||
        _hasTopLevelDeclaration(css, normalized);
    final bool inInternal =
        _internalPropertyPresent(html, selectors, normalized) ||
        _internalScaffoldPresent(html, normalized);
    final bool inInline = _inlinePropertyPresent(
      html: html,
      checks: checks,
      property: normalized,
    );

    return switch (method) {
      ClueMethod.external => inCss,
      ClueMethod.internal => inInternal,
      ClueMethod.inline => inInline,
      ClueMethod.any => inCss || inInternal || inInline,
    };
  }

  /// Inserts [property] at the correct place for the challenge's CSS method.
  ///
  /// Existing code is never rewritten. If the property is already present, the
  /// returned [ClueEdit.added] is false and both sources are unchanged.
  static ClueEdit addProperty({
    required String html,
    required String css,
    required String property,
    required List<StyleCheck> checks,
  }) {
    final String normalized = normalizeProperty(property);
    if (normalized.isEmpty) {
      return ClueEdit(html: html, css: css, added: false);
    }

    switch (methodFor(checks)) {
      case ClueMethod.external:
      case ClueMethod.any:
        if (propertyPresent(
          html: html,
          css: css,
          property: normalized,
          checks: checks,
        )) {
          return ClueEdit(html: html, css: css, added: false);
        }
        final Set<String> cssSelectors = _selectorsFor(checks, normalized);
        String nextCss = css;
        if (cssSelectors.isEmpty) {
          nextCss = _appendToCss(css, normalized);
        } else {
          for (final String selector in cssSelectors) {
            nextCss = _ensureRuleDeclaration(
              nextCss,
              selector,
              normalized,
              null,
            );
          }
        }
        return ClueEdit(html: html, css: nextCss, added: nextCss != css);
      case ClueMethod.internal:
        if (propertyPresent(
          html: html,
          css: css,
          property: normalized,
          checks: checks,
        )) {
          return ClueEdit(html: html, css: css, added: false);
        }
        final Set<String> internalSelectors = _selectorsFor(checks, normalized);
        String nextHtml = html;
        if (internalSelectors.isEmpty) {
          nextHtml = _appendToInternalStyle(html, normalized);
        } else {
          for (final String selector in internalSelectors) {
            nextHtml = _addInternalDeclaration(
              nextHtml,
              selector,
              normalized,
              null,
            );
          }
        }
        return ClueEdit(html: nextHtml, css: css, added: nextHtml != html);
      case ClueMethod.inline:
        final String updated = _addInlineProperty(
          html: html,
          checks: checks,
          property: normalized,
        );
        return ClueEdit(html: updated, css: css, added: updated != html);
    }
  }

  /// Fills in the expected example value for [property] in the correct place.
  ///
  /// Unlike [addProperty], this replaces the empty scaffold value (for example
  /// `color:` becomes `color: red;`) and leaves every other declaration alone.
  static ClueEdit addValue({
    required String html,
    required String css,
    required String property,
    required List<StyleCheck> checks,
  }) {
    final String normalized = normalizeProperty(property);
    final List<StyleCheck> matches = <StyleCheck>[
      for (final StyleCheck check in checks)
        if (normalizeProperty(check.property) == normalized) check,
    ];
    if (normalized.isEmpty || matches.isEmpty) {
      return ClueEdit(html: html, css: css, added: false);
    }

    switch (methodFor(checks)) {
      case ClueMethod.external:
      case ClueMethod.any:
        String next = css;
        for (final StyleCheck check in matches) {
          final String example = exampleValue(normalized, check.expected);
          final String selector = check.selector.trim();
          if (selector.isEmpty) {
            next = _appendToCss(next, '$normalized: $example');
          } else {
            next = _ensureRuleDeclaration(next, selector, normalized, example);
          }
        }
        return ClueEdit(html: html, css: next, added: next != css);
      case ClueMethod.internal:
        String next = html;
        for (final StyleCheck check in matches) {
          final String example = exampleValue(normalized, check.expected);
          final String selector = check.selector.trim();
          if (selector.isEmpty) {
            next = _appendToInternalStyle(next, '$normalized: $example');
          } else {
            next = _addInternalDeclaration(next, selector, normalized, example);
          }
        }
        return ClueEdit(html: next, css: css, added: next != html);
      case ClueMethod.inline:
        final String next = _setInlineValues(
          html: html,
          checks: matches,
          property: normalized,
        );
        return ClueEdit(html: next, css: css, added: next != html);
    }
  }

  /// Makes sure internal-CSS boxes have a `<style>` block to write in.
  static String ensureInternalStyle(String html) {
    if (RegExp(r'<style\b', caseSensitive: false).hasMatch(html)) {
      return html;
    }
    const String style = '<style>\n\n</style>';
    final List<RegExpMatch> closingBody = RegExp(
      r'</body\s*>',
      caseSensitive: false,
    ).allMatches(html).toList();
    if (closingBody.isNotEmpty) {
      final RegExpMatch match = closingBody.last;
      return '${html.substring(0, match.start)}\n$style\n'
          '${html.substring(match.start)}';
    }
    final String trimmed = html.trimRight();
    return trimmed.isEmpty ? style : '$trimmed\n$style';
  }

  /// Adds (or updates) [property] inside the rule for [selector] in [sheet].
  ///
  /// When no matching rule exists, a new rule block is appended so the
  /// declaration is always lined up on the element it belongs to.
  static String _ensureRuleDeclaration(
    String sheet,
    String selector,
    String property,
    String? value,
  ) {
    final String target = _normalizeSelector(selector);
    if (target.isEmpty) {
      return sheet;
    }

    final RegExp rules = RegExp(r'([^{}]+)\{([^{}]*)\}');
    for (final RegExpMatch match in rules.allMatches(sheet)) {
      final String head = (match.group(1) ?? '').trim();
      if (head.isEmpty || head.startsWith('@')) {
        continue;
      }
      final bool matches = head
          .split(',')
          .map(_normalizeSelector)
          .contains(target);
      if (!matches) {
        continue;
      }
      final String block = match.group(2) ?? '';
      final String updated = _setDeclarationInBlock(block, property, value);
      if (updated == block) {
        return sheet;
      }
      final String rule = match.group(0) ?? '';
      final int open = rule.indexOf('{');
      final int close = rule.lastIndexOf('}');
      final String rebuilt =
          '${rule.substring(0, open + 1)}$updated${rule.substring(close)}';
      return sheet.replaceRange(match.start, match.end, rebuilt);
    }

    final String declaration = _declarationText(property, value);
    final String rule = '$selector {\n  $declaration\n}';
    final String trimmed = sheet.trimRight();
    if (trimmed.isEmpty) {
      return rule;
    }
    return '$trimmed\n$rule';
  }

  static String _setDeclarationInBlock(
    String block,
    String property,
    String? value,
  ) {
    final RegExp pattern = RegExp(
      r'(^|[;{\s])' + RegExp.escape(property) + r'\s*:\s*([^;}]*)',
      caseSensitive: false,
    );
    final RegExpMatch? match = pattern.firstMatch(block);
    if (match != null) {
      final String existing = (match.group(2) ?? '').trim();
      // A value clue never rewrites a value the student already got right
      // (a color name and its hex code count as the same value).
      if (value != null && existing.isNotEmpty && sameValue(existing, value)) {
        return block;
      }
      final String lead = match.group(1) ?? '';
      return block.replaceRange(
        match.start,
        match.end,
        '$lead$property: ${value ?? ''}',
      );
    }

    final String declaration = _declarationText(property, value);
    final bool trailingNewline = block.endsWith('\n');
    final String trimmed = block.trimRight();
    if (trimmed.isEmpty) {
      return '\n  $declaration\n';
    }
    final String body = trimmed.endsWith(';') ? trimmed : '$trimmed;';
    return '$body\n  $declaration${trailingNewline ? '\n' : ''}';
  }

  static String _declarationText(String property, String? value) =>
      value == null ? '$property: ;' : '$property: $value;';

  /// Adds [property] inside the last `<style>` block, under [selector].
  static String _addInternalDeclaration(
    String html,
    String selector,
    String property,
    String? value,
  ) {
    final List<RegExpMatch> blocks = RegExp(
      r'<style\b[^>]*>([\s\S]*?)</style\s*>',
      caseSensitive: false,
    ).allMatches(html).toList();

    if (blocks.isEmpty) {
      final String withStyle = ensureInternalStyle(html);
      if (withStyle == html) {
        return '$html\n<style>\n$property:\n</style>';
      }
      return _addInternalDeclaration(withStyle, selector, property, value);
    }

    final RegExpMatch block = blocks.last;
    final String content = block.group(1) ?? '';
    final String updated = selector.trim().isEmpty
        ? _appendToCss(content, property)
        : _ensureRuleDeclaration(content, selector, property, value);
    final String tag = block.group(0) ?? '';
    final int open = tag.indexOf('>', tag.indexOf('<style')) + 1;
    final int close = tag.toLowerCase().lastIndexOf('</style');
    final String rebuilt = close <= open
        ? '$tag$updated'
        : '${tag.substring(0, open)}$updated${tag.substring(close)}';
    return html.replaceRange(block.start, block.end, rebuilt);
  }

  static String _setInlineValues({
    required String html,
    required List<StyleCheck> checks,
    required String property,
  }) {
    final StringBuffer buffer = StringBuffer();
    int cursor = 0;
    bool changed = false;

    for (final _OpeningTag tag in _openingTags(html)) {
      String? expected;
      for (final StyleCheck check in checks) {
        if (_matchesSelector(tag, check.selector)) {
          expected = exampleValue(property, check.expected);
          break;
        }
      }
      if (expected == null) {
        continue;
      }
      final String updated = _setStyleValue(tag.attributes, property, expected);
      if (updated == tag.attributes) {
        continue;
      }
      buffer.write(html.substring(cursor, tag.start));
      buffer.write('<${tag.rawName}$updated>');
      cursor = tag.end;
      changed = true;
    }

    if (!changed) {
      return html;
    }
    buffer.write(html.substring(cursor));
    return buffer.toString();
  }

  static String _setStyleValue(
    String attributes,
    String property,
    String expected,
  ) {
    final RegExpMatch? match = _styleAttribute.firstMatch(attributes);
    if (match == null) {
      final String base = attributes.trimRight();
      return '$base style="$property: $expected;"';
    }

    final String lead = match.group(1) ?? '';
    final String quote = match.group(2) ?? '"';
    final String value = match.group(3) ?? '';
    final String updated = _replaceStyleDeclaration(value, property, expected);
    if (updated == value) {
      return attributes;
    }
    return attributes.replaceRange(
      match.start,
      match.end,
      '$lead'
      'style=$quote$updated$quote',
    );
  }

  static String _replaceStyleDeclaration(
    String value,
    String property,
    String expected,
  ) {
    final RegExp pattern = RegExp(
      r'(^|[;{\s])' + RegExp.escape(property) + r'\s*:\s*([^;}]*)(;?)',
      caseSensitive: false,
    );
    final RegExpMatch? match = pattern.firstMatch(value);
    if (match != null) {
      final String existing = (match.group(2) ?? '').trim();
      if (existing.isNotEmpty && sameValue(existing, expected)) {
        return value;
      }
      return value.replaceRange(
        match.start,
        match.end,
        '${match.group(1) ?? ''}$property: $expected;',
      );
    }

    final String trimmed = value.trimRight();
    if (trimmed.isEmpty) {
      return '$property: $expected;';
    }
    if (trimmed.endsWith(';')) {
      return '$trimmed $property: $expected;';
    }
    return '$trimmed; $property: $expected;';
  }

  static String _appendToCss(String css, String property) {
    if (css.isEmpty) {
      return '$property:';
    }
    final StringBuffer buffer = StringBuffer(css);
    if (!css.endsWith('\n')) {
      buffer.write('\n');
    }
    buffer.write('$property:');
    return buffer.toString();
  }

  static String _appendToInternalStyle(String html, String property) {
    final List<RegExpMatch> closings = RegExp(
      r'</style\s*>',
      caseSensitive: false,
    ).allMatches(html).toList();

    if (closings.isEmpty) {
      final String withStyle = ensureInternalStyle(html);
      if (withStyle == html) {
        return '$html\n<style>\n$property:\n</style>';
      }
      return _appendToInternalStyle(withStyle, property);
    }

    final RegExpMatch closing = closings.last;
    final String before = html.substring(0, closing.start);
    final String after = html.substring(closing.start);
    final bool needsBreak = before.isNotEmpty && !before.endsWith('\n');
    return '$before${needsBreak ? '\n' : ''}$property:\n$after';
  }

  static bool _hasDeclaration(String text, String property) {
    if (text.isEmpty) {
      return false;
    }
    final RegExp pattern = RegExp(
      r'(?:^|[;{\s])' + RegExp.escape(property) + r'\s*:',
      caseSensitive: false,
      multiLine: true,
    );
    return pattern.hasMatch(text);
  }

  /// True when every [selector] already has [property] in a CSS rule.
  static bool _externalPropertyPresent(
    String css,
    Set<String> selectors,
    String property,
  ) {
    if (selectors.isEmpty) {
      return false;
    }
    for (final String selector in selectors) {
      if (!_selectorHasDeclaration(css, selector, property)) {
        return false;
      }
    }
    return true;
  }

  /// True when every [selector] already has [property] inside a style block.
  static bool _internalPropertyPresent(
    String html,
    Set<String> selectors,
    String property,
  ) {
    if (selectors.isEmpty) {
      return false;
    }
    final List<String> contents = _styleContents(html).toList();
    for (final String selector in selectors) {
      final bool found = contents.any(
        (String content) =>
            _selectorHasDeclaration(content, selector, property),
      );
      if (!found) {
        return false;
      }
    }
    return true;
  }

  static bool _internalScaffoldPresent(String html, String property) =>
      _styleContents(html)
          .any((String content) => _hasTopLevelDeclaration(content, property));

  static bool _selectorHasDeclaration(
    String css,
    String selector,
    String property,
  ) {
    if (css.trim().isEmpty) {
      return false;
    }
    final String target = _normalizeSelector(selector);
    for (final RegExpMatch match in RegExp(
      r'([^{}]+)\{([^{}]*)\}',
    ).allMatches(_stripComments(css))) {
      final String head = (match.group(1) ?? '').trim();
      if (head.isEmpty || head.startsWith('@')) {
        continue;
      }
      final bool matches = head
          .split(',')
          .map(_normalizeSelector)
          .contains(target);
      if (!matches) {
        continue;
      }
      if (_hasDeclaration(match.group(2) ?? '', property)) {
        return true;
      }
    }
    return false;
  }

  /// True when the bare scaffold line (`color:` with no selector) already
  /// exists at the top level of the stylesheet.
  static bool _hasTopLevelDeclaration(String text, String property) {
    if (text.isEmpty) {
      return false;
    }
    final RegExp pattern = RegExp(
      r'^\s*' + RegExp.escape(property) + r'\s*:',
      caseSensitive: false,
    );

    int depth = 0;
    int lineStart = 0;
    while (lineStart <= text.length) {
      int lineEnd = text.indexOf('\n', lineStart);
      if (lineEnd == -1) {
        lineEnd = text.length;
      }
      if (depth == 0 && pattern.hasMatch(text.substring(lineStart, lineEnd))) {
        return true;
      }
      final String line = text.substring(lineStart, lineEnd);
      depth += '{'.allMatches(line).length - '}'.allMatches(line).length;
      if (depth < 0) {
        depth = 0;
      }
      if (lineEnd >= text.length) {
        break;
      }
      lineStart = lineEnd + 1;
    }
    return false;
  }

  static String _normalizeSelector(String selector) =>
      selector.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

  static String _stripComments(String css) =>
      css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');

  static Iterable<String> _styleContents(String html) sync* {
    final RegExp pattern = RegExp(
      r'<style\b[^>]*>([\s\S]*?)</style\s*>',
      caseSensitive: false,
    );
    for (final RegExpMatch match in pattern.allMatches(html)) {
      yield match.group(1) ?? '';
    }
  }

  static bool _inlinePropertyPresent({
    required String html,
    required List<StyleCheck> checks,
    required String property,
  }) {
    final Set<String> selectors = _selectorsFor(checks, property);
    if (selectors.isEmpty) {
      return true;
    }
    final List<_OpeningTag> targets = _openingTags(html)
        .where((tag) => _matchesAny(tag, selectors))
        .toList();
    if (targets.isEmpty) {
      // Nothing to target, so there is nothing useful to add.
      return true;
    }
    return targets.every((tag) => _tagHasProperty(tag, property));
  }

  static String _addInlineProperty({
    required String html,
    required List<StyleCheck> checks,
    required String property,
  }) {
    final Set<String> selectors = _selectorsFor(checks, property);
    if (selectors.isEmpty) {
      return html;
    }

    final StringBuffer buffer = StringBuffer();
    int cursor = 0;
    bool changed = false;

    for (final _OpeningTag tag in _openingTags(html)) {
      if (!_matchesAny(tag, selectors) || _tagHasProperty(tag, property)) {
        continue;
      }
      buffer.write(html.substring(cursor, tag.start));
      buffer.write(
        '<${tag.rawName}${_withStyleProperty(tag.attributes, property)}>',
      );
      cursor = tag.end;
      changed = true;
    }

    if (!changed) {
      return html;
    }
    buffer.write(html.substring(cursor));
    return buffer.toString();
  }

  static Set<String> _allSelectors(List<StyleCheck> checks) {
    return <String>{
      for (final StyleCheck check in checks) check.selector.trim(),
    }..removeWhere((String selector) => selector.isEmpty);
  }

  static Set<String> _selectorsFor(List<StyleCheck> checks, String property) {
    return <String>{
      for (final StyleCheck check in checks)
        if (normalizeProperty(check.property) == property)
          check.selector.trim(),
    }..removeWhere((String selector) => selector.isEmpty);
  }

  static bool _matchesAny(_OpeningTag tag, Set<String> selectors) {
    for (final String selector in selectors) {
      if (_matchesSelector(tag, selector)) {
        return true;
      }
    }
    return false;
  }

  static bool _matchesSelector(_OpeningTag tag, String selector) {
    final String value = selector.trim();
    if (value.startsWith('#')) {
      return _attribute(tag.attributes, 'id')?.trim() == value.substring(1);
    }
    if (value.startsWith('.')) {
      final String? classes = _attribute(tag.attributes, 'class');
      if (classes == null) {
        return false;
      }
      return classes
          .split(RegExp(r'\s+'))
          .where((String item) => item.isNotEmpty)
          .contains(value.substring(1));
    }
    if (RegExp(r'^[a-zA-Z][\w-]*$').hasMatch(value)) {
      return tag.name == value.toLowerCase();
    }
    // Complex selectors are not mutated; the bundled inline challenges only
    // use simple #id and .class selectors.
    return false;
  }

  static String? _attribute(String attributes, String name) {
    final RegExp pattern = RegExp(
      "(?:^|\\s)${RegExp.escape(name)}\\s*=\\s*([\"'])([\\s\\S]*?)\\1",
      caseSensitive: false,
    );
    return pattern.firstMatch(attributes)?.group(2);
  }

  static bool _tagHasProperty(_OpeningTag tag, String property) {
    final RegExpMatch? match = _styleAttribute.firstMatch(tag.attributes);
    if (match == null) {
      return false;
    }
    return _hasDeclaration(match.group(3) ?? '', property);
  }

  static String _withStyleProperty(String attributes, String property) {
    final RegExpMatch? match = _styleAttribute.firstMatch(attributes);
    if (match == null) {
      final String base = attributes.trimRight();
      return '$base style="$property:"';
    }

    final String lead = match.group(1) ?? '';
    final String quote = match.group(2) ?? '"';
    final String value = match.group(3) ?? '';
    final String updated = _appendStyleValue(value, property);
    return attributes.replaceRange(
      match.start,
      match.end,
      '$lead'
      'style=$quote$updated$quote',
    );
  }

  static String _appendStyleValue(String value, String property) {
    final String trimmed = value.trimRight();
    if (trimmed.isEmpty) {
      return '$property:';
    }
    if (trimmed.endsWith(';')) {
      return '$trimmed $property:';
    }
    return '$trimmed; $property:';
  }

  static final RegExp _styleAttribute = RegExp(
    r'''(^|\s)style\s*=\s*(["'])([\s\S]*?)\2''',
    caseSensitive: false,
  );

  static Iterable<_OpeningTag> _openingTags(String html) sync* {
    final RegExp pattern = RegExp(
      r'''<([a-zA-Z][a-zA-Z0-9-]*)((?:[^>"']|"[^"]*"|'[^']*')*)>''',
    );
    for (final RegExpMatch match in pattern.allMatches(html)) {
      final String rawName = match.group(1) ?? '';
      yield _OpeningTag(
        name: rawName.toLowerCase(),
        rawName: rawName,
        attributes: match.group(2) ?? '',
        start: match.start,
        end: match.end,
      );
    }
  }
}

class _OpeningTag {
  const _OpeningTag({
    required this.name,
    required this.rawName,
    required this.attributes,
    required this.start,
    required this.end,
  });

  final String name;
  final String rawName;
  final String attributes;
  final int start;
  final int end;
}
