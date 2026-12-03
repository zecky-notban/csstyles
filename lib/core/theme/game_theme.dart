import 'package:flutter/material.dart';

@immutable
class GameTheme extends ThemeExtension<GameTheme> {
  const GameTheme({
    required this.available,
    required this.inProgress,
    required this.completed,
    required this.locked,
    required this.xp,
    required this.danger,
    required this.mysteryGlow,
    required this.editorBackground,
    required this.editorSurface,
    required this.previewBackground,
    required this.mysteryGradient,
  });

  factory GameTheme.light() {
    return const GameTheme(
      available: Color(0xFF2E9E4F),
      inProgress: Color(0xFFE58A00),
      completed: Color(0xFF2E9E4F),
      locked: Color(0xFF8A8DA3),
      xp: Color(0xFFE0A800),
      danger: Color(0xFFBA1A1A),
      mysteryGlow: Color(0xFFE52521),
      editorBackground: Color(0xFFFFF8E7),
      editorSurface: Color(0xFFFFFFFF),
      previewBackground: Color(0xFFFFFFFF),
      mysteryGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFFF6B6B), Color(0xFFE52521)],
      ),
    );
  }

  factory GameTheme.dark() {
    return const GameTheme(
      available: Color(0xFF7BE495),
      inProgress: Color(0xFFFFD166),
      completed: Color(0xFF7BE495),
      locked: Color(0xFF8A93B2),
      xp: Color(0xFFFFD166),
      danger: Color(0xFFFFB4AB),
      mysteryGlow: Color(0xFFFF8A80),
      editorBackground: Color(0xFF0E1326),
      editorSurface: Color(0xFF151B33),
      previewBackground: Color(0xFFF8F8FB),
      mysteryGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFFF6B6B), Color(0xFFB32020)],
      ),
    );
  }

  final Color available;
  final Color inProgress;
  final Color completed;
  final Color locked;
  final Color xp;
  final Color danger;
  final Color mysteryGlow;
  final Color editorBackground;
  final Color editorSurface;
  final Color previewBackground;
  final LinearGradient mysteryGradient;

  static GameTheme of(BuildContext context) {
    return Theme.of(context).extension<GameTheme>() ?? GameTheme.dark();
  }

  @override
  GameTheme copyWith({
    Color? available,
    Color? inProgress,
    Color? completed,
    Color? locked,
    Color? xp,
    Color? danger,
    Color? mysteryGlow,
    Color? editorBackground,
    Color? editorSurface,
    Color? previewBackground,
    LinearGradient? mysteryGradient,
  }) {
    return GameTheme(
      available: available ?? this.available,
      inProgress: inProgress ?? this.inProgress,
      completed: completed ?? this.completed,
      locked: locked ?? this.locked,
      xp: xp ?? this.xp,
      danger: danger ?? this.danger,
      mysteryGlow: mysteryGlow ?? this.mysteryGlow,
      editorBackground: editorBackground ?? this.editorBackground,
      editorSurface: editorSurface ?? this.editorSurface,
      previewBackground: previewBackground ?? this.previewBackground,
      mysteryGradient: mysteryGradient ?? this.mysteryGradient,
    );
  }

  @override
  GameTheme lerp(ThemeExtension<GameTheme>? other, double t) {
    if (other is! GameTheme) {
      return this;
    }
    return GameTheme(
      available: Color.lerp(available, other.available, t)!,
      inProgress: Color.lerp(inProgress, other.inProgress, t)!,
      completed: Color.lerp(completed, other.completed, t)!,
      locked: Color.lerp(locked, other.locked, t)!,
      xp: Color.lerp(xp, other.xp, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      mysteryGlow: Color.lerp(mysteryGlow, other.mysteryGlow, t)!,
      editorBackground: Color.lerp(
        editorBackground,
        other.editorBackground,
        t,
      )!,
      editorSurface: Color.lerp(editorSurface, other.editorSurface, t)!,
      previewBackground: Color.lerp(
        previewBackground,
        other.previewBackground,
        t,
      )!,
      mysteryGradient:
          LinearGradient.lerp(mysteryGradient, other.mysteryGradient, t) ??
          mysteryGradient,
    );
  }
}
