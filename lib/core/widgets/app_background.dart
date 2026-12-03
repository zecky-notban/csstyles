import 'package:flutter/material.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const <Color>[Color(0xFF0B1026), Color(0xFF1B2A54)]
              : const <Color>[Color(0xFF9BD4FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: CustomPaint(
        painter: _SkyPainter(isDark: isDark),
        child: child,
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (isDark) {
      _paintStars(canvas, size);
      _paintMoon(canvas, size);
    } else {
      _paintSun(canvas, size);
      _paintClouds(canvas, size);
    }
    _paintHills(canvas, size);
  }

  void _paintSun(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.86, size.height * 0.10);
    final double radius = size.shortestSide * 0.055;
    final Paint glow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          const Color(0xFFFFE066).withValues(alpha: 0.30),
          const Color(0xFFFFE066).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2.6));
    canvas.drawCircle(center, radius * 2.6, glow);
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: 0.85),
    );
  }

  void _paintMoon(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.86, size.height * 0.10);
    final double radius = size.shortestSide * 0.045;
    final Paint glow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          const Color(0xFFFDF3C8).withValues(alpha: 0.22),
          const Color(0xFFFDF3C8).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2.6));
    canvas.drawCircle(center, radius * 2.6, glow);
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFFDF3C8).withValues(alpha: 0.9),
    );
  }

  void _paintClouds(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = Colors.white.withValues(alpha: 0.40);
    final double unit = size.shortestSide;
    _cloud(
      canvas,
      Offset(size.width * 0.20, size.height * 0.14),
      unit * 0.060,
      paint,
    );
    _cloud(
      canvas,
      Offset(size.width * 0.62, size.height * 0.07),
      unit * 0.048,
      paint,
    );
    _cloud(
      canvas,
      Offset(size.width * 0.40, size.height * 0.30),
      unit * 0.040,
      paint,
    );
  }

  void _cloud(Canvas canvas, Offset center, double radius, Paint paint) {
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(
      center.translate(-radius * 0.95, radius * 0.14),
      radius * 0.75,
      paint,
    );
    canvas.drawCircle(
      center.translate(radius * 0.95, radius * 0.16),
      radius * 0.8,
      paint,
    );
    canvas.drawCircle(
      center.translate(-radius * 0.22, -radius * 0.5),
      radius * 0.68,
      paint,
    );
    canvas.drawCircle(
      center.translate(radius * 0.42, -radius * 0.38),
      radius * 0.58,
      paint,
    );
  }

  void _paintStars(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    final List<Offset> stars = <Offset>[
      Offset(size.width * 0.12, size.height * 0.10),
      Offset(size.width * 0.30, size.height * 0.05),
      Offset(size.width * 0.48, size.height * 0.14),
      Offset(size.width * 0.66, size.height * 0.07),
      Offset(size.width * 0.90, size.height * 0.24),
      Offset(size.width * 0.22, size.height * 0.27),
      Offset(size.width * 0.72, size.height * 0.32),
      Offset(size.width * 0.05, size.height * 0.36),
    ];
    for (final Offset star in stars) {
      canvas.drawCircle(star, 1.6, paint);
    }
  }

  void _paintHills(Canvas canvas, Size size) {
    final double base = size.height;
    final Paint back = Paint()
      ..color = (isDark ? const Color(0xFF235C33) : const Color(0xFF74D086))
          .withValues(alpha: 0.22);
    final Paint front = Paint()
      ..color = (isDark ? const Color(0xFF16482A) : const Color(0xFF47B368))
          .withValues(alpha: 0.26);

    final Path hillsBack = Path()
      ..moveTo(0, base)
      ..lineTo(0, base - size.height * 0.10)
      ..quadraticBezierTo(
        size.width * 0.25,
        base - size.height * 0.18,
        size.width * 0.5,
        base - size.height * 0.11,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        base - size.height * 0.05,
        size.width,
        base - size.height * 0.13,
      )
      ..lineTo(size.width, base)
      ..close();
    canvas.drawPath(hillsBack, back);

    final Path hillsFront = Path()
      ..moveTo(0, base)
      ..lineTo(0, base - size.height * 0.05)
      ..quadraticBezierTo(
        size.width * 0.30,
        base - size.height * 0.11,
        size.width * 0.6,
        base - size.height * 0.05,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        base - size.height * 0.01,
        size.width,
        base - size.height * 0.07,
      )
      ..lineTo(size.width, base)
      ..close();
    canvas.drawPath(hillsFront, front);
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) => oldDelegate.isDark != isDark;
}
