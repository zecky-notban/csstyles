import 'package:flutter/material.dart';

import '../theme/game_theme.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 96, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final GameTheme game = GameTheme.of(context);
    final double radius = size * 0.28;

    return Semantics(
      label: 'Mystery tile logo',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: game.mysteryGradient,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: game.mysteryGlow.withValues(alpha: 0.30),
                blurRadius: size * 0.35,
                offset: Offset(0, size * 0.10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned(
                  top: size * 0.17,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: size * 0.10,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                Align(
                  child: Container(
                    width: size * 0.12,
                    height: size,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                Icon(
                  Icons.question_mark_rounded,
                  size: size * 0.46,
                  color: Colors.white,
                ),
                Positioned(
                  top: size * 0.06,
                  left: size * 0.08,
                  right: size * 0.08,
                  child: Container(
                    height: size * 0.045,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(size),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
