import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/challenge_content.dart';

abstract interface class ContentSource {
  Future<List<String>> listJsonAssets();

  Future<String> readText(String assetKey);
}

class BundledContentSource implements ContentSource {
  const BundledContentSource();

  static final RegExp _levelAssetPattern = RegExp(
    r'^assets/challenges/level_(\d+)/[^/]+\.json$',
  );

  @override
  Future<List<String>> listJsonAssets() async {
    final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(
      rootBundle,
    );
    return manifest
        .listAssets()
        .where(_levelAssetPattern.hasMatch)
        .toList(growable: false)
      ..sort();
  }

  @override
  Future<String> readText(String assetKey) {
    return rootBundle.loadString(assetKey);
  }
}

class InMemoryContentSource implements ContentSource {
  const InMemoryContentSource(this.files);

  final Map<String, String> files;

  @override
  Future<List<String>> listJsonAssets() async {
    final List<String> keys = files.keys.toList(growable: false)..sort();
    return keys;
  }

  @override
  Future<String> readText(String assetKey) async {
    final String? text = files[assetKey];
    if (text == null) {
      throw StateError('Missing content asset: $assetKey');
    }
    return text;
  }
}

class ChallengeContentLoader {
  const ChallengeContentLoader(this.source);

  final ContentSource source;

  static final RegExp _levelFolderPattern = RegExp(
    r'^assets/challenges/level_(\d+)/',
  );

  static const int supportedSchemaVersion = 1;
  static const int maxBoxesPerLevel = 8;

  static const Set<String> allowedProperties = <String>{
    'color',
    'background-color',
    'font-size',
    'font-weight',
    'font-style',
    'font-family',
    'text-align',
    'text-transform',
    'text-decoration',
    'letter-spacing',
    'line-height',
    'margin',
    'margin-top',
    'margin-right',
    'margin-bottom',
    'margin-left',
    'padding',
    'padding-top',
    'padding-right',
    'padding-bottom',
    'padding-left',
    'border',
    'border-width',
    'border-color',
    'border-style',
    'border-radius',
    'display',
    'width',
    'height',
    'opacity',
    'box-shadow',
  };

  static const Set<String> allowedSources = <String>{
    'any',
    'external',
    'internal',
    'inline',
  };

  Future<ContentLibrary> load() async {
    final List<String> assets = await source.listJsonAssets();

    final Map<int, List<String>> byLevel = <int, List<String>>{};
    for (final String asset in assets) {
      final int? level = _levelFromPath(asset);
      if (level == null) {
        continue;
      }
      byLevel.putIfAbsent(level, () => <String>[]).add(asset);
    }

    final List<ChallengeLevel> levels = <ChallengeLevel>[];
    final List<ContentIssue> issues = <ContentIssue>[];

    for (final int levelNumber in byLevel.keys.toList()..sort()) {
      final List<String> files = byLevel[levelNumber]!..sort();

      if (files.length != 1) {
        issues.add(
          ContentIssue(
            level: levelNumber,
            file: 'assets/challenges/level_$levelNumber/',
            message:
                'Expected exactly one level JSON file, found ${files.length}.',
          ),
        );
        continue;
      }

      final String file = files.single;
      try {
        final String text = await source.readText(file);
        levels.add(_parseLevel(text, file: file, expectedLevel: levelNumber));
      } on _ContentFormatException catch (error) {
        issues.add(
          ContentIssue(level: levelNumber, file: file, message: error.message),
        );
      } catch (error) {
        issues.add(
          ContentIssue(
            level: levelNumber,
            file: file,
            message: 'Could not read or parse this file: $error',
          ),
        );
      }
    }

    levels.sort(
      (ChallengeLevel a, ChallengeLevel b) => a.number.compareTo(b.number),
    );
    return ContentLibrary(levels: levels, issues: issues);
  }

  int? _levelFromPath(String asset) {
    final RegExpMatch? match = _levelFolderPattern.firstMatch(asset);
    if (match == null) {
      return null;
    }
    return int.tryParse(match.group(1)!);
  }

  ChallengeLevel _parseLevel(
    String text, {
    required String file,
    required int expectedLevel,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (error) {
      throw _ContentFormatException('Invalid JSON: $error');
    }

    final Map<String, dynamic> root = _map(decoded, 'root');

    final int schemaVersion = _int(root, 'schemaVersion', 'schemaVersion');
    if (schemaVersion != supportedSchemaVersion) {
      throw _ContentFormatException(
        'Unsupported schemaVersion $schemaVersion. This build supports '
        '$supportedSchemaVersion.',
      );
    }

    final int levelNumber = _int(root, 'level', 'level');
    if (levelNumber < 1 || levelNumber > 6) {
      throw _ContentFormatException(
        'level must be between 1 and 6, but it is $levelNumber.',
      );
    }
    if (levelNumber != expectedLevel) {
      throw _ContentFormatException(
        'level is $levelNumber but the file lives in the level_$expectedLevel '
        'folder.',
      );
    }

    final String title = _string(root, 'title', 'title', maxLength: 80);
    final String subtitle = _optionalString(root, 'subtitle', 'subtitle');
    final int passingScore = _optionalInt(
      root,
      'passingScore',
      'passingScore',
      fallback: 70,
      min: 0,
      max: 100,
    );

    final double cornerRadius = _cornerRadius(root);

    final List<Object?> boxesRaw = _list(root, 'boxes', 'boxes');
    if (boxesRaw.isEmpty) {
      throw const _ContentFormatException(
        'A level must contain at least one tile.',
      );
    }
    if (boxesRaw.length > maxBoxesPerLevel) {
      throw _ContentFormatException(
        'A level has ${boxesRaw.length} tiles; the maximum is '
        '$maxBoxesPerLevel.',
      );
    }

    final List<MysteryBox> boxes = <MysteryBox>[];
    final Set<String> boxIds = <String>{};

    for (int index = 0; index < boxesRaw.length; index++) {
      final String path = 'boxes[$index]';
      final MysteryBox box = _parseBox(boxesRaw[index], path, passingScore);

      if (!boxIds.add(box.id)) {
        throw _ContentFormatException(
          '$path.id "${box.id}" is used more than once in this level.',
        );
      }
      boxes.add(box);
    }

    return ChallengeLevel(
      number: levelNumber,
      title: title,
      subtitle: subtitle,
      passingScore: passingScore,
      cornerRadius: cornerRadius,
      boxes: List<MysteryBox>.unmodifiable(boxes),
    );
  }

  MysteryBox _parseBox(Object? raw, String path, int levelPassingScore) {
    final Map<String, dynamic> map = _map(raw, path);

    final String id = _string(map, 'id', '$path.id', maxLength: 32);
    if (!RegExp(r'^[a-z0-9][a-z0-9_-]*$').hasMatch(id)) {
      throw _ContentFormatException(
        '$path.id "$id" must use lowercase letters, digits, "-" or "_".',
      );
    }

    final List<Object?> checksRaw = _list(map, 'checks', '$path.checks');
    if (checksRaw.isEmpty) {
      throw _ContentFormatException('$path.checks must not be empty.');
    }

    final List<StyleCheck> checks = <StyleCheck>[];
    final Set<String> checkIds = <String>{};

    for (int index = 0; index < checksRaw.length; index++) {
      final String checkPath = '$path.checks[$index]';
      final StyleCheck check = _parseCheck(checksRaw[index], checkPath);
      if (!checkIds.add(check.id)) {
        throw _ContentFormatException(
          '$checkPath.id "${check.id}" is used more than once in this tile.',
        );
      }
      checks.add(check);
    }

    final int passingScore = _optionalInt(
      map,
      'passingScore',
      '$path.passingScore',
      fallback: levelPassingScore,
      min: 0,
      max: 100,
    );

    final List<SolveInstruction> instructions = <SolveInstruction>[];
    final List<Object?>? instructionsRaw = _optionalList(
      map,
      'instructions',
      '$path.instructions',
    );
    if (instructionsRaw != null) {
      for (int index = 0; index < instructionsRaw.length; index++) {
        instructions.add(
          _parseInstruction(
            instructionsRaw[index],
            '$path.instructions[$index]',
          ),
        );
      }
    }

    return MysteryBox(
      id: id,
      title: _string(map, 'title', '$path.title', maxLength: 80),
      teaser: _string(map, 'teaser', '$path.teaser', maxLength: 160),
      brief: _string(map, 'brief', '$path.brief', maxLength: 400),
      instructions: List<SolveInstruction>.unmodifiable(instructions),
      clue: _optionalString(map, 'clue', '$path.clue'),
      starterHtml: _string(map, 'starterHtml', '$path.starterHtml'),
      starterCss: _optionalString(map, 'starterCss', '$path.starterCss'),
      passingScore: passingScore,
      checks: List<StyleCheck>.unmodifiable(checks),
    );
  }

  /// Roles that mark an instruction line as a section subtitle.
  ///
  /// `sub-title` is the label used by the bundled content, but a subtitle is
  /// recognised by its role rather than by one literal word: `subtitle`,
  /// `subheader`, `subheading` and their dashed forms all count.
  static const Set<String> _subtitleRoles = <String>{
    'subtitle',
    'sub-title',
    'subtitle-text',
    'subheader',
    'sub-header',
    'subheading',
    'sub-heading',
  };

  static final RegExp _headingMarker = RegExp(r'^#{1,3}\s*(.+)$');

  static final RegExp _subtitleMarker = RegExp(
    r'^#\s*(?:sub-?title|sub-?header|sub-?heading)\b[\s:\u2014\u2013-]*(.*)$',
    caseSensitive: false,
  );

  /// Reads one "How to solve" line, keeping subtitle text exactly as written.
  SolveInstruction _parseInstruction(Object? raw, String path) {
    if (raw is String) {
      final String text = raw.trim();
      if (text.isEmpty) {
        throw _ContentFormatException('$path must be a non-empty string.');
      }

      final RegExpMatch? subtitle = _subtitleMarker.firstMatch(text);
      if (subtitle != null) {
        final String body = (subtitle.group(1) ?? '').trim();
        if (body.isNotEmpty) {
          return SolveInstruction.subtitle(body);
        }
      }
      final RegExpMatch? heading = _headingMarker.firstMatch(text);
      if (heading != null) {
        final String body = (heading.group(1) ?? '').trim();
        if (body.isNotEmpty) {
          return SolveInstruction.subtitle(body);
        }
      }
      return SolveInstruction.step(text);
    }

    if (raw is Map<String, dynamic>) {
      final String role = (raw['role'] ?? raw['type'] ?? raw['kind'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final Object? subtitleText = raw['subtitle'];
      final bool isSubtitle =
          _subtitleRoles.contains(role) || subtitleText is String;
      final Object? body = subtitleText is String
          ? subtitleText
          : (raw['text'] ?? raw['step']);
      if (body is! String || body.trim().isEmpty) {
        throw _ContentFormatException(
          '$path must contain a non-empty "text" string.',
        );
      }
      final String text = body.trim();
      return isSubtitle
          ? SolveInstruction.subtitle(text)
          : SolveInstruction.step(text);
    }

    throw _ContentFormatException(
      '$path must be a string or an object with a "text" field.',
    );
  }

  /// Reads the level's corner rounding from `cornerRadius` (or the older
  /// `borderRadius` spelling), defaulting to
  /// [ChallengeLevel.defaultCornerRadius].
  double _cornerRadius(Map<String, dynamic> root) {
    final Object? value = root['cornerRadius'] ?? root['borderRadius'];
    if (value == null) {
      return ChallengeLevel.defaultCornerRadius;
    }
    if (value is! num) {
      throw const _ContentFormatException(
        'cornerRadius must be a number of pixels.',
      );
    }
    final double radius = value.toDouble();
    if (radius < 0 || radius > 64) {
      throw _ContentFormatException(
        'cornerRadius must be between 0 and 64, but it is $radius.',
      );
    }
    return radius;
  }

  StyleCheck _parseCheck(Object? raw, String path) {
    final Map<String, dynamic> map = _map(raw, path);

    final String property = _string(map, 'property', '$path.property');
    if (!allowedProperties.contains(property)) {
      throw _ContentFormatException(
        '$path.property "$property" is not a supported CSS property.',
      );
    }

    final String source = _optionalString(
      map,
      'source',
      '$path.source',
    ).trim().toLowerCase();
    if (source.isNotEmpty && !allowedSources.contains(source)) {
      throw _ContentFormatException(
        '$path.source "$source" must be one of '
        '${allowedSources.join(', ')}.',
      );
    }

    return StyleCheck(
      id: _string(map, 'id', '$path.id', maxLength: 40),
      label: _string(map, 'label', '$path.label', maxLength: 120),
      selector: _string(map, 'selector', '$path.selector', maxLength: 200),
      property: property,
      expected: _string(map, 'expected', '$path.expected', maxLength: 120),
      points: _optionalInt(
        map,
        'points',
        '$path.points',
        fallback: 0,
        min: 0,
        max: 100,
      ),
      source: source.isEmpty ? 'any' : source,
    );
  }

  Map<String, dynamic> _map(Object? value, String path) {
    if (value is! Map<String, dynamic>) {
      throw _ContentFormatException('$path must be a JSON object.');
    }
    return value;
  }

  List<Object?> _list(Map<String, dynamic> map, String key, String path) {
    final Object? value = map[key];
    if (value is! List<Object?>) {
      throw _ContentFormatException('$path must be an array.');
    }
    return value;
  }

  List<Object?>? _optionalList(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    if (!map.containsKey(key)) {
      return null;
    }
    return _list(map, key, path);
  }

  String _string(
    Map<String, dynamic> map,
    String key,
    String path, {
    int? maxLength,
  }) {
    final Object? value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw _ContentFormatException('$path must be a non-empty string.');
    }
    final String trimmed = value.trim();
    if (maxLength != null && trimmed.length > maxLength) {
      throw _ContentFormatException(
        '$path must be $maxLength characters or fewer.',
      );
    }
    return trimmed;
  }

  String _optionalString(Map<String, dynamic> map, String key, String path) {
    final Object? value = map[key];
    if (value == null) {
      return '';
    }
    if (value is! String) {
      throw _ContentFormatException('$path must be a string.');
    }
    return value.trim();
  }

  int _int(
    Map<String, dynamic> map,
    String key,
    String path, {
    int? min,
    int? max,
  }) {
    final Object? value = map[key];
    if (value is! int) {
      throw _ContentFormatException('$path must be an integer.');
    }
    if (min != null && value < min) {
      throw _ContentFormatException('$path must be at least $min.');
    }
    if (max != null && value > max) {
      throw _ContentFormatException('$path must be at most $max.');
    }
    return value;
  }

  int _optionalInt(
    Map<String, dynamic> map,
    String key,
    String path, {
    required int fallback,
    int? min,
    int? max,
  }) {
    if (!map.containsKey(key)) {
      return fallback;
    }
    return _int(map, key, path, min: min, max: max);
  }
}

class _ContentFormatException implements Exception {
  const _ContentFormatException(this.message);

  final String message;
}
