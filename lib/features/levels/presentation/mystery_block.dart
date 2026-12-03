import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../content/domain/challenge_content.dart';

/// Colours actually painted on a tile for each state. Legends and status
/// labels reuse them so their indicators match the tiles they describe.
abstract final class BoxColors {
  /// Sealed tile: amber.
  static const Color available = Color(0xFFFFC400);

  /// Opened but not yet cleared: violet.
  static const Color inProgress = Color(0xFF6C4DF6);

  /// Cleared: green.
  static const Color cleared = Color(0xFF2E9E6B);

  /// Given up: warm grey.
  static const Color givenUp = Color(0xFF6E6A63);

  /// Level choice limit used up: blue grey.
  static const Color locked = Color(0xFF5C6577);

  /// Darker amber for small text on a light surface.
  static const Color availableText = Color(0xFF9A5B00);
}

class MysteryBlock extends StatefulWidget {
  const MysteryBlock({
    required this.number,
    required this.box,
    required this.revealed,
    required this.completed,
    required this.onTap,
    this.abandoned = false,
    this.locked = false,
    this.size = 118,
    this.radius,
    super.key,
  });

  final int number;
  final MysteryBox box;
  final bool revealed;
  final bool completed;

  final bool abandoned;

  final bool locked;

  final VoidCallback? onTap;
  final double size;

  /// Corner rounding in pixels. Falls back to a proportional radius so a
  /// custom level radius can be seen on the tiles themselves.
  final double? radius;

  double get resolvedRadius => radius ?? size * 0.08;

  @override
  State<MysteryBlock> createState() => _MysteryBlockState();
}

class _MysteryBlockState extends State<MysteryBlock>
    with TickerProviderStateMixin {
  bool _pressed = false;
  bool _bumped = false;

  late final AnimationController _float;
  late final AnimationController _shine;

  @override
  void initState() {
    super.initState();

    _float = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 1500 + (widget.number % 5) * 170),
    )..repeat(reverse: true);

    _shine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _float.dispose();
    _shine.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  void _bump() {
    if (_bumped) {
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    setState(() => _bumped = true);
    Future.delayed(const Duration(milliseconds: 220), () {
      if (mounted) {
        setState(() => _bumped = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final _BlockSkin skin = _skinFor();
    final double size = widget.size;

    final bool tappable = widget.onTap != null;
    final bool sealed =
        !widget.completed &&
        !widget.abandoned &&
        !widget.locked &&
        !widget.revealed;

    return Semantics(
      button: tappable,
      enabled: tappable,
      label: widget.completed
          ? 'Tile ${widget.number}, ${widget.box.title}, completed.'
          : widget.abandoned
          ? 'Tile ${widget.number}, ${widget.box.title}, given up.'
          : widget.locked
          ? 'Tile ${widget.number}, locked. The level choice limit is used up.'
          : widget.revealed
          ? 'Tile ${widget.number}, ${widget.box.title}. Tap to open.'
          : 'Mystery tile ${widget.number}. Tap to open.',
      child: GestureDetector(
        onTapDown: tappable
            ? (_) {
                _setPressed(true);
                _bump();
              }
            : null,
        onTapUp: tappable ? (_) => _setPressed(false) : null,
        onTapCancel: tappable ? () => _setPressed(false) : null,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _float,
          builder: (BuildContext context, Widget? child) {
            final double wave = _float.value * 2 - 1;
            final double bob = tappable ? wave * (size * 0.025) : 0;
            final double tilt = tappable ? wave * 0.012 : 0;
            return Transform.translate(
              offset: Offset(0, bob),
              child: Transform.rotate(angle: tilt, child: child),
            );
          },
          child: AnimatedSlide(
            offset: _bumped ? const Offset(0, -0.12) : Offset.zero,
            duration: const Duration(milliseconds: 130),
            curve: Curves.elasticOut,
            child: AnimatedScale(
              scale: _pressed ? 0.96 : 1,
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              child: SizedBox(
                width: size,
                height: size,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.resolvedRadius),
                    border: Border.all(color: skin.border, width: 4),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: skin.gradient,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: skin.shadow,
                        offset: const Offset(0, 8),
                        blurRadius: 0,
                      ),
                      BoxShadow(
                        color: skin.glow.withValues(alpha: 0.35),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: Padding(
                          padding: EdgeInsets.all(size * 0.055),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: skin.bevelLight,
                                  width: 3,
                                ),
                                left: BorderSide(
                                  color: skin.bevelLight,
                                  width: 3,
                                ),
                                bottom: BorderSide(
                                  color: skin.bevelDark,
                                  width: 3,
                                ),
                                right: BorderSide(
                                  color: skin.bevelDark,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      for (final Alignment alignment in <Alignment>[
                        Alignment.topLeft,
                        Alignment.topRight,
                        Alignment.bottomLeft,
                        Alignment.bottomRight,
                      ])
                        Align(
                          alignment: alignment,
                          child: Padding(
                            padding: EdgeInsets.all(size * 0.10),
                            child: _Rivet(
                              color: skin.rivet,
                              size: size * 0.085,
                            ),
                          ),
                        ),
                      if (sealed) _shineOverlay(size),
                      Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          switchInCurve: Curves.easeOutBack,
                          transitionBuilder:
                              (Widget child, Animation<double> animation) {
                                return ScaleTransition(
                                  scale: animation,
                                  child: FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                                );
                              },
                          child: widget.completed
                              ? Icon(
                                  Icons.check_rounded,
                                  key: const ValueKey<String>('complete'),
                                  size: size * 0.46,
                                  color: Colors.white,
                                )
                              : widget.abandoned
                              ? Icon(
                                  Icons.block_rounded,
                                  key: const ValueKey<String>('abandoned'),
                                  size: size * 0.42,
                                  color: Colors.white,
                                )
                              : widget.locked
                              ? Icon(
                                  Icons.lock_rounded,
                                  key: const ValueKey<String>('locked'),
                                  size: size * 0.38,
                                  color: Colors.white,
                                )
                              : widget.revealed
                              ? Icon(
                                  _iconFor(widget.box),
                                  key: const ValueKey<String>('revealed'),
                                  size: size * 0.4,
                                  color: Colors.white,
                                )
                              : _QuestionMark(
                                  key: const ValueKey<String>('sealed'),
                                  size: size * 0.52,
                                  outline: skin.border,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shineOverlay(double size) {
    return Positioned.fill(
      child: IgnorePointer(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.resolvedRadius),
          child: AnimatedBuilder(
            animation: _shine,
            builder: (BuildContext context, Widget? child) {
              final double travel = (_shine.value * 2 - 1) * size * 1.7;
              return Transform.translate(
                offset: Offset(travel, 0),
                child: Transform.rotate(
                  angle: 0.5,
                  child: Center(
                    child: Container(
                      width: size * 0.30,
                      height: size * 2.2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Colors.white.withValues(alpha: 0),
                            Colors.white.withValues(alpha: 0.30),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  _BlockSkin _skinFor() {
    if (widget.completed) {
      return _BlockSkin(
        gradient: const <Color>[Color(0xFF7DE2A8), Color(0xFF2E9E6B)],
        border: const Color(0xFF145B3E),
        shadow: const Color(0xFF0E4330),
        glow: BoxColors.cleared,
        bevelLight: const Color(0xFFC5F5DC),
        bevelDark: const Color(0xFF0E4330),
        rivet: const Color(0xFF145B3E),
      );
    }
    if (widget.abandoned) {
      return _BlockSkin(
        gradient: const <Color>[Color(0xFFB0A9A0), Color(0xFF6E6A63)],
        border: const Color(0xFF3C3A36),
        shadow: const Color(0xFF2A2825),
        glow: BoxColors.givenUp,
        bevelLight: const Color(0xFFD8D2C8),
        bevelDark: const Color(0xFF4A4741),
        rivet: const Color(0xFF3C3A36),
      );
    }
    if (widget.locked) {
      return _BlockSkin(
        gradient: const <Color>[Color(0xFF9AA3B2), Color(0xFF5C6577)],
        border: const Color(0xFF333A47),
        shadow: const Color(0xFF242A34),
        glow: BoxColors.locked,
        bevelLight: const Color(0xFFC7CEDB),
        bevelDark: const Color(0xFF3E4653),
        rivet: const Color(0xFF333A47),
      );
    }
    if (widget.revealed) {
      return _BlockSkin(
        gradient: const <Color>[Color(0xFFB9A7FF), Color(0xFF6C4DF6)],
        border: const Color(0xFF342080),
        shadow: const Color(0xFF281A66),
        glow: BoxColors.inProgress,
        bevelLight: const Color(0xFFE4DCFF),
        bevelDark: const Color(0xFF1E1352),
        rivet: const Color(0xFF342080),
      );
    }

    return const _BlockSkin(
      gradient: <Color>[Color(0xFFFFE24B), Color(0xFFF5A300)],
      border: Color(0xFF5C2E00),
      shadow: Color(0xFF7A3E00),
      glow: BoxColors.available,
      bevelLight: Color(0xFFFFF3B0),
      bevelDark: Color(0xFFB35E00),
      rivet: Color(0xFF5C2E00),
    );
  }

  IconData _iconFor(MysteryBox box) {
    final Set<String> properties = box.checks
        .map((StyleCheck check) => check.property)
        .toSet();
    if (properties.contains('background-color')) {
      return Icons.format_color_fill_rounded;
    }
    if (properties.contains('color')) {
      return Icons.format_color_text_rounded;
    }
    return Icons.auto_awesome_rounded;
  }
}

class _QuestionMark extends StatelessWidget {
  const _QuestionMark({required this.size, required this.outline, super.key});

  final double size;
  final Color outline;

  @override
  Widget build(BuildContext context) {
    return Text(
      '?',
      style: TextStyle(
        fontSize: size,
        height: 1,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        shadows: <Shadow>[
          Shadow(color: outline, offset: const Offset(2.4, 0)),
          Shadow(color: outline, offset: const Offset(-2.4, 0)),
          Shadow(color: outline, offset: const Offset(0, 2.4)),
          Shadow(color: outline, offset: const Offset(0, -2.4)),
          Shadow(color: outline, offset: const Offset(0, 5)),
        ],
      ),
    );
  }
}

class _Rivet extends StatelessWidget {
  const _Rivet({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Align(
            alignment: const Alignment(-0.35, -0.35),
            child: Container(
              width: size * 0.42,
              height: size * 0.42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockSkin {
  const _BlockSkin({
    required this.gradient,
    required this.border,
    required this.shadow,
    required this.glow,
    required this.bevelLight,
    required this.bevelDark,
    required this.rivet,
  });

  final List<Color> gradient;
  final Color border;
  final Color shadow;
  final Color glow;
  final Color bevelLight;
  final Color bevelDark;
  final Color rivet;
}
