import 'package:flutter/foundation.dart';

@immutable
class ContentLibrary {
  const ContentLibrary({required this.levels, required this.issues});

  const ContentLibrary.empty()
    : levels = const <ChallengeLevel>[],
      issues = const <ContentIssue>[];

  final List<ChallengeLevel> levels;
  final List<ContentIssue> issues;

  bool get isEmpty => levels.isEmpty;

  int get installedLevelCount => levels.length;

  int get boxCount => levels.fold(
    0,
    (int total, ChallengeLevel level) => total + level.boxes.length,
  );

  ChallengeLevel? level(int number) {
    for (final ChallengeLevel level in levels) {
      if (level.number == number) {
        return level;
      }
    }
    return null;
  }
}

@immutable
class ChallengeLevel {
  const ChallengeLevel({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.passingScore,
    required this.boxes,
    this.cornerRadius = defaultCornerRadius,
  });

  /// Corner rounding used by the level screens and its tiles.
  static const double defaultCornerRadius = 20;

  final int number;
  final String title;
  final String subtitle;
  final int passingScore;
  final List<MysteryBox> boxes;

  /// Corner radius in pixels taken from the level pack. Defaults to `20`.
  final double cornerRadius;

  int get totalPoints =>
      boxes.fold(0, (int total, MysteryBox box) => total + box.maxPoints);

  MysteryBox? box(String id) {
    for (final MysteryBox box in boxes) {
      if (box.id == id) {
        return box;
      }
    }
    return null;
  }

  int indexOfBox(String id) {
    for (int index = 0; index < boxes.length; index++) {
      if (boxes[index].id == id) {
        return index;
      }
    }
    return -1;
  }
}

@immutable
class MysteryBox {
  const MysteryBox({
    required this.id,
    required this.title,
    required this.teaser,
    required this.brief,
    required this.instructions,
    required this.starterHtml,
    this.clue = '',
    required this.starterCss,
    required this.passingScore,
    required this.checks,
  });

  final String id;
  final String title;
  final String teaser;
  final String brief;
  final List<SolveInstruction> instructions;

  final String clue;

  final String starterHtml;
  final String starterCss;
  final int passingScore;
  final List<StyleCheck> checks;

  int get maxPoints =>
      checks.fold(0, (int total, StyleCheck check) => total + check.points);
}

/// What a line of the "How to solve" section is.
enum InstructionKind { step, subtitle }

/// One line of the "How to solve" section.
///
/// Subtitles are section headings inside the instructions. Their original
/// text is preserved and they are never numbered as if they were steps.
@immutable
class SolveInstruction {
  const SolveInstruction({
    required this.text,
    this.kind = InstructionKind.step,
  });

  const SolveInstruction.step(this.text) : kind = InstructionKind.step;

  const SolveInstruction.subtitle(this.text) : kind = InstructionKind.subtitle;

  final String text;
  final InstructionKind kind;

  bool get isSubtitle => kind == InstructionKind.subtitle;

  @override
  bool operator ==(Object other) =>
      other is SolveInstruction && other.text == text && other.kind == kind;

  @override
  int get hashCode => Object.hash(text, kind);

  @override
  String toString() => 'SolveInstruction(${kind.name}: $text)';
}

@immutable
class StyleCheck {
  const StyleCheck({
    required this.id,
    required this.label,
    required this.selector,
    required this.property,
    required this.expected,
    required this.points,
    this.source = 'any',
  });

  final String id;
  final String label;
  final String selector;
  final String property;
  final String expected;
  final int points;

  final String source;
}

@immutable
class ContentIssue {
  const ContentIssue({required this.file, required this.message, this.level});

  final String file;
  final String message;
  final int? level;

  String get summary => level == null ? file : 'Level $level · $file';

  @override
  String toString() => '$summary: $message';
}
