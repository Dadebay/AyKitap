import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'snowfall.dart';

/// The app's logo, wearing its New Year hat while [kNewYearTheme] is on.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size, this.radius = 0});

  final double size;

  /// Corner rounding of the everyday artwork. The festive one is a cut-out
  /// whose hat overhangs the icon, so it is always shown whole.
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Artwork is ~1254 px; decode it at the size it is drawn.
    final cacheWidth = (size * MediaQuery.devicePixelRatioOf(context)).round();
    if (kNewYearTheme) {
      return Image.asset('assets/images/logo_newyear.webp',
          width: size,
          height: size,
          cacheWidth: cacheWidth,
          fit: BoxFit.contain);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset('assets/images/logo.webp',
          width: size, height: size, cacheWidth: cacheWidth, fit: BoxFit.cover),
    );
  }
}

/// The logo writing itself: its lines of text run in one after another, the
/// bookmark drops out of the last one, then the finished artwork takes over.
class AnimatedAppLogo extends StatelessWidget {
  const AnimatedAppLogo(
      {super.key,
      required this.animation,
      required this.size,
      this.radius = 0});

  final Animation<double> animation;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final artwork = AppLogo(size: size, radius: radius);
    return AnimatedBuilder(
      animation: animation,
      child: artwork,
      builder: (context, child) {
        final t = animation.value;
        if (t >= 1) return child!;
        final reveal =
            const Interval(0.8, 1, curve: Curves.easeOut).transform(t);
        return SizedBox.square(
          dimension: size,
          child: Stack(fit: StackFit.expand, children: [
            Opacity(
              opacity: 1 - reveal,
              child: CustomPaint(
                painter: _LogoLinesPainter(t, festive: kNewYearTheme),
              ),
            ),
            if (reveal > 0) Opacity(opacity: reveal, child: child),
          ]),
        );
      },
    );
  }
}

class _LogoLinesPainter extends CustomPainter {
  _LogoLinesPainter(this.t, {required this.festive});

  final double t;
  final bool festive;

  static const _yellow = Color(0xFFFFD07A);
  static const _pink = Color(0xFFFF6FA3);
  static const _purple = Color(0xFF8F52FF);

  // Where the dark tile sits in each square artwork, and the shapes on it, all
  // measured off the images so the final cross-fade lands on the same spots.
  static const _tile = Rect.fromLTRB(0.077, 0.061, 0.937, 0.930);
  static const _festiveTile = Rect.fromLTRB(0.104, 0.132, 0.976, 1.0);

  double _phase(double begin, double end) =>
      Interval(begin, end, curve: Curves.easeOutCubic).transform(t);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = festive ? _festiveTile : _tile;
    final tile = Rect.fromLTRB(unit.left * size.width, unit.top * size.height,
        unit.right * size.width, unit.bottom * size.height);
    final dy = festive ? 0.027 : 0.0;
    Rect at(double l, double t, double r, double b) => Rect.fromLTRB(
        tile.left + l * tile.width,
        tile.top + (t + dy) * tile.height,
        tile.left + r * tile.width,
        tile.top + (b + dy) * tile.height);

    canvas.drawRRect(
      RRect.fromRectAndRadius(tile, Radius.circular(tile.width * 0.21)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D1B4A), Color(0xFF03041F)],
        ).createShader(tile),
    );

    void line(Rect full, double progress, List<Color> colors) {
      if (progress <= 0) return;
      final rect = Rect.fromLTWH(full.left, full.top,
          math.max(full.height, full.width * progress), full.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(full.height / 2)),
        Paint()
          ..color = Colors.white.withValues(alpha: math.min(1, progress * 4))
          ..shader = LinearGradient(colors: colors).createShader(full),
      );
    }

    line(at(0.232, 0.189, 0.766, 0.325), _phase(0.10, 0.40),
        const [_yellow, Color(0xFFFFB077)]);
    line(at(0.232, 0.375, 0.766, 0.511), _phase(0.22, 0.52),
        const [Color(0xFFFFBE66), _pink]);
    line(at(0.232, 0.561, 0.821, 0.696), _phase(0.34, 0.64),
        const [_pink, Color(0xFFC04CF5), _purple]);

    final drop = _phase(0.52, 0.80);
    if (drop <= 0) return;
    final full = at(0.232, 0.561, 0.430, 0.829);
    final bottom = full.top + full.height * (0.5 + 0.5 * drop);
    final notch = full.width * 0.32 * drop;
    final r = Radius.circular(full.width * 0.33);
    canvas.drawPath(
      Path()
        ..moveTo(full.left, bottom)
        ..lineTo(full.left, full.top + r.y)
        ..arcToPoint(Offset(full.left + r.x, full.top), radius: r)
        ..lineTo(full.right, full.top)
        ..lineTo(full.right, bottom)
        ..lineTo(full.center.dx, bottom - notch)
        ..close(),
      Paint()
        ..color = Colors.white.withValues(alpha: math.min(1, drop * 4))
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFB077), _pink, _purple],
        ).createShader(full),
    );
  }

  @override
  bool shouldRepaint(_LogoLinesPainter old) =>
      old.t != t || old.festive != festive;
}
