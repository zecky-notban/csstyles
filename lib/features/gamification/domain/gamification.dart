import 'package:flutter/material.dart';

/// XP rules. XP only comes from solving challenges, never from viewing or
/// revisiting finished content.
abstract final class Xp {
  /// Paid once in the whole game, the first time any tile is opened.
  static const int openBox = 5;

  /// Paid for each tile's first successful solve.
  static const int correctTile = 5;

  /// Paid every time a student solves another group of three tiles.
  static const int tilesPerBonus = 3;
  static const int threeTileBonus = 5;

  /// One clue always costs the same, no matter the level or the box.
  static const int clueCost = 20;
}

enum CssConcept { colors, typography, spacing, layout }

extension CssConceptInfo on CssConcept {
  String get label => switch (this) {
    CssConcept.colors => 'Colors',
    CssConcept.typography => 'Typography',
    CssConcept.spacing => 'Spacing & Borders',
    CssConcept.layout => 'Layout & Flexbox',
  };

  IconData get icon => switch (this) {
    CssConcept.colors => Icons.palette_rounded,
    CssConcept.typography => Icons.text_fields_rounded,
    CssConcept.spacing => Icons.crop_free_rounded,
    CssConcept.layout => Icons.view_column_rounded,
  };
}

const Map<CssConcept, List<String>> kClues = <CssConcept, List<String>>{
  CssConcept.colors: <String>[
    'The words have vanished into the page. Give them a color bright enough to read.',
    'A badge sits invisibly on the card. Paint the surface behind it so it pops.',
    'Everything is the same dull grey. Give the heading and the body two different tones.',
    'A button melts into its background. Change the color of the shape behind it.',
  ],
  CssConcept.typography: <String>[
    'The headline is the same size as the small print. Make the big idea look big.',
    'One sentence needs to shout, but not get any taller. Make its strokes heavier.',
    'The letters are crushed shoulder to shoulder. Give each one a little space.',
    'The title is whispering in lowercase. Make it shout in capitals.',
  ],
  CssConcept.spacing: <String>[
    'The text is pressed against the card walls. Push it inward from the edge.',
    'Two headings are glued together. Add room underneath the first so they breathe.',
    'A sharp rectangle wants to be a soft pill. Round its corners until it feels gentle.',
    'A plain panel floats on nothing. Give it a soft shadow so it lifts off the page.',
  ],
  CssConcept.layout: <String>[
    'Your website has four children standing in a line, one under the other. Make them stand side by side.',
    'A lonely title hugs the left wall. Move it to the middle of its tile.',
    'A card sprawls across the whole screen. Give it a fixed width so it stops stretching.',
    'A row of chips should flow in one direction. Decide how the block arranges its children.',
  ],
};

CssConcept conceptForProperties(Iterable<String> properties) {
  final Set<String> props = properties
      .map((String property) => property.trim().toLowerCase())
      .toSet();
  bool any(bool Function(String) test) => props.any(test);

  if (any(
    (String p) =>
        p == 'display' ||
        p == 'width' ||
        p == 'height' ||
        p == 'text-align' ||
        p.startsWith('flex') ||
        p.startsWith('justify') ||
        p.startsWith('align'),
  )) {
    return CssConcept.layout;
  }
  if (any(
    (String p) =>
        p.startsWith('margin') ||
        p.startsWith('padding') ||
        p == 'border-radius' ||
        p == 'border' ||
        p.startsWith('border-') ||
        p == 'box-shadow',
  )) {
    return CssConcept.spacing;
  }
  if (any(
    (String p) =>
        p.startsWith('font') ||
        p == 'letter-spacing' ||
        p == 'line-height' ||
        p == 'text-transform' ||
        p == 'text-decoration',
  )) {
    return CssConcept.typography;
  }
  return CssConcept.colors;
}

/// A collectible badge. Achievements are separate from XP: they never pay XP,
/// they only recognise what the student has already done.
@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.target = 1,
  });

  final String id;
  final String title;

  /// Explains exactly what the student has to do to unlock the badge.
  final String description;

  final IconData icon;

  /// How much progress is needed. `1` means the badge unlocks at once.
  final int target;
}

const List<Achievement> kAchievements = <Achievement>[
  Achievement(
    id: 'first_open',
    title: 'First Tile',
    description: 'Open your first mystery tile.',
    icon: Icons.inventory_2_rounded,
  ),
  Achievement(
    id: 'first_clear',
    title: 'Tile Breaker',
    description: 'Solve your first tile by passing all of its checks.',
    icon: Icons.check_circle_rounded,
  ),
  Achievement(
    id: 'tile_10',
    title: 'Ten Down',
    description: 'Solve 10 tiles for the first time.',
    icon: Icons.grid_view_rounded,
    target: 10,
  ),
  Achievement(
    id: 'tile_20',
    title: 'Tile Veteran',
    description: 'Solve 20 tiles for the first time.',
    icon: Icons.workspace_premium_rounded,
    target: 20,
  ),
  Achievement(
    id: 'level_clear',
    title: 'Level Clear',
    description: 'Solve 3 tiles in one level.',
    icon: Icons.flag_rounded,
  ),
  Achievement(
    id: 'level_3',
    title: 'Half Way',
    description: 'Solve 3 tiles in 3 different levels.',
    icon: Icons.trending_up_rounded,
    target: 3,
  ),
  Achievement(
    id: 'level_6',
    title: 'Vault Master',
    description: 'Solve 3 tiles in all 6 levels.',
    icon: Icons.emoji_events_rounded,
    target: 6,
  ),
  Achievement(
    id: 'first_clue',
    title: 'Code Detective',
    description: 'Buy your first clue with XP.',
    icon: Icons.search_rounded,
  ),
  Achievement(
    id: 'clue_5',
    title: 'Clue Collector',
    description: 'Buy 5 clues across your challenges.',
    icon: Icons.lightbulb_rounded,
    target: 5,
  ),
  Achievement(
    id: 'speedy',
    title: 'Speedy Coder',
    description: 'Solve 3 tiles in under 5 minutes each.',
    icon: Icons.bolt_rounded,
    target: 3,
  ),
  Achievement(
    id: 'no_hints',
    title: 'Lone Wolf',
    description: 'Solve 5 tiles without buying a clue for them.',
    icon: Icons.psychology_alt_rounded,
    target: 5,
  ),
  Achievement(
    id: 'hex_master',
    title: 'Hex Master',
    description: 'Solve 6 tiles using hex color codes.',
    icon: Icons.tag_rounded,
    target: 6,
  ),
  Achievement(
    id: 'flawless',
    title: 'Flawless Run',
    description: 'Solve 3 tiles in all 6 levels without a teacher reset.',
    icon: Icons.auto_awesome_rounded,
    target: 6,
  ),
];
