import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/game_theme.dart';
import '../../../../core/widgets/animations.dart';
import '../../../content/application/level_status.dart';

class LevelPathMap extends StatelessWidget {
  const LevelPathMap({required this.statuses, this.onLevelTap, super.key});

  final List<LevelStatus> statuses;
  final void Function(LevelStatus status)? onLevelTap;

  @override
  Widget build(BuildContext context) {
    final GameTheme game = GameTheme.of(context);
    final int current = _currentIndex(statuses);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double nodeSize = (constraints.maxWidth / 8).clamp(38.0, 58.0);
        return Row(
          children: <Widget>[
            for (int i = 0; i < statuses.length; i++) ...<Widget>[
              _LevelNode(
                status: statuses[i],
                size: nodeSize,
                isCurrent: i == current,
                onTap: statuses[i].canPlay
                    ? () => onLevelTap?.call(statuses[i])
                    : null,
              ),
              if (i < statuses.length - 1)
                Expanded(
                  child: _Connector(
                    filled: statuses[i + 1].isUnlocked,
                    color: statuses[i].isComplete
                        ? game.completed
                        : game.available,
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  int _currentIndex(List<LevelStatus> statuses) {
    for (int i = 0; i < statuses.length; i++) {
      if (statuses[i].canPlay && !statuses[i].isCleared) {
        return i;
      }
    }
    int fallback = 0;
    for (int i = 0; i < statuses.length; i++) {
      if (statuses[i].canPlay) {
        fallback = i;
      }
    }
    return fallback;
  }
}

class _LevelNode extends StatelessWidget {
  const _LevelNode({
    required this.status,
    required this.size,
    required this.isCurrent,
    required this.onTap,
  });

  final LevelStatus status;
  final double size;
  final bool isCurrent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GameTheme game = GameTheme.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final bool unlocked = status.canPlay;

    final bool complete = status.isCleared;
    final bool hasContent = status.hasContent;

    final Color color = !hasContent
        ? game.locked
        : !unlocked
        ? game.locked
        : complete
        ? game.completed
        : status.completedBoxes > 0
        ? game.inProgress
        : game.available;

    final double target = complete
        ? 1
        : unlocked
        ? math.max(status.completion, 0.14)
        : 0;

    final Widget center = complete
        ? Icon(Icons.check_rounded, size: size * 0.5, color: color)
        : unlocked
        ? Text(
            '${status.number}',
            style: TextStyle(
              fontSize: size * 0.42,
              height: 1,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          )
        : Icon(Icons.lock_rounded, size: size * 0.4, color: color);

    final Widget node = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scheme.surface,
        boxShadow: isCurrent && unlocked
            ? <BoxShadow>[
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: target),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double value, Widget? child) {
          return CustomPaint(
            painter: _RingPainter(
              progress: value,
              color: color,
              track: color.withValues(alpha: 0.18),
            ),
            child: child,
          );
        },
        child: Center(child: center),
      ),
    );

    return Tooltip(
      message: complete
          ? 'Level ${status.number} complete'
          : unlocked
          ? 'Level ${status.number}'
          : (status.lockReason ?? 'Locked'),
      child: GestureDetector(
        onTap: onTap,
        child: isCurrent && unlocked
            ? PulsingGlow(maxScale: 1.06, child: node)
            : node,
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.filled, required this.color});

  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        height: 5,
        decoration: BoxDecoration(
          color: filled ? color : scheme.outlineVariant.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double stroke = math.max(3, size.shortestSide * 0.09);
    final double radius = (size.shortestSide - stroke) / 2;

    final Paint trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final Paint arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0, 1),
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.track != track;
  }
}
