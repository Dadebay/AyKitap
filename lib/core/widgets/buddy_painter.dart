import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'buddy_brain.dart';
import 'snowfall.dart';

/// Names are saved in preferences: rename one and its owners get the default.
enum BuddyKind { pompom, cat, owl, bunny, lamb, book }

/// Earned by reading, in this order; see `BuddyCare.outfitDays`.
enum BuddyOutfit { scarf, cape, medal, crown }

const _navy = Color(0xFF0D1B4A);
const _yellow = Color(0xFFFFD07A);
const _peach = Color(0xFFFFB077);
const _pink = Color(0xFFFF6FA3);
const _purple = Color(0xFF8F52FF);
const _sunset = [_yellow, _peach, _pink, _purple];

Color _along(List<Color> colors, double t) {
  if (colors.length == 1) return colors.first;
  final at = t.clamp(0.0, 1.0) * (colors.length - 1);
  final i = math.min(colors.length - 2, at.floor());
  return Color.lerp(colors[i], colors[i + 1], at - i)!;
}

/// A closed book seen from the front: the one it takes off the [BuddyShelf].
void paintBuddyBook(Canvas canvas, Rect rect, Color color) {
  canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
      Paint()..color = color);
  canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, 3, rect.height),
      Paint()..color = const Color(0x40000000));
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(
              rect.left + 6, rect.top + 5, rect.right - 3, rect.top + 8),
          const Radius.circular(1.5)),
      Paint()..color = const Color(0xCCFFFFFF));
}

/// Draws one buddy. Everything is in its own units: feet at (0, 0), up is
/// negative, about 90 units tall; [paint] scales that to the widget.
class BuddyPainter extends CustomPainter {
  BuddyPainter(this.kind, this.brain, this.time) : super(repaint: time);

  final BuddyKind kind;
  final BuddyBrain brain;
  final ValueNotifier<double> time;

  static const _height = 114.0; // bunny ears, with room for a bounce

  /// Fur is hundreds of strokes, so each tuft is drawn once and reused as an
  /// image; only its lean changes from frame to frame.
  static final Map<String, ui.Image> _tufts = {};
  static const _tuftScale = 4.0;

  double get _t => time.value;
  bool get _asleep => brain.mood == BuddyMood.sleep;
  bool get _happy => brain.mood == BuddyMood.cheer;
  bool get _reading => brain.mood == BuddyMood.read;
  bool get _sulking => brain.mood == BuddyMood.sulk;
  bool get _dizzy => brain.isDizzy;
  bool get _sad =>
      brain.neglect > 0 && !_happy && !_asleep && !_sulking && !_dizzy;
  bool _wears(BuddyOutfit outfit) => outfit.index < brain.outfits;
  bool get _aloft =>
      brain.mood == BuddyMood.held || brain.mood == BuddyMood.fly;

  // The empty corner above the ears belongs to the page underneath.
  @override
  bool? hitTest(Offset position) => position.dy > 26;

  @override
  void paint(Canvas canvas, Size size) {
    final hopping = brain.mood == BuddyMood.hop;
    final jump = _happy ? math.sin(_t * 11).abs() * 10 : 0.0;
    final scale = size.height / _height;

    canvas.save();
    canvas.translate(size.width / 2, size.height - 3);
    canvas.scale(scale);
    if (!hopping && !_asleep && !_aloft) {
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(0, 0), width: 50 - jump, height: 7),
          Paint()..color = const Color(0x40000000));
    }
    canvas.translate(0, -jump);
    if (_aloft) {
      // Swings from the reader's fingers, tumbles in the air.
      canvas.translate(0, -40);
      canvas.rotate(brain.tilt);
      canvas.translate(0, 40);
    }
    if (brain.mood == BuddyMood.dizzy) canvas.rotate(math.sin(_t * 5) * 0.12);
    if (_sulking) canvas.translate(math.sin(_t * 30) * 0.5, 0);
    if (!brain.facingRight) canvas.scale(-1, 1);
    final squash = hopping
        ? 1 + 0.10 * math.sin(brain.hop * math.pi)
        : 1 + 0.022 * math.sin(_t * (_asleep ? 1.7 : 3.4));
    canvas.scale(1 / squash, squash);
    if (brain.mood == BuddyMood.walk) canvas.rotate(math.sin(_t * 9) * 0.045);
    // Lies back on the pillow; the blanket hides the feet.
    if (_asleep) canvas.rotate(-0.45);
    // Leans over the books while it chooses.
    if (brain.mood == BuddyMood.pick) {
      canvas.rotate(0.1 + math.sin(_t * 5) * 0.05);
    }

    // The dirt has to stick to the buddy, not to the page behind it.
    final dirty = brain.neglect >= 3;
    if (dirty) canvas.saveLayer(null, Paint());
    final (neckY, neckWidth) = switch (kind) {
      BuddyKind.pompom => (-17.0, 25.0),
      BuddyKind.cat => (-28.0, 20.0),
      BuddyKind.owl => (-25.0, 26.0),
      BuddyKind.bunny => (-28.0, 19.0),
      BuddyKind.lamb => (-17.0, 21.0),
      BuddyKind.book => (-33.0, 27.0),
    };
    if (_wears(BuddyOutfit.cape)) _cape(canvas, neckY, neckWidth);
    final hatY = switch (kind) {
      BuddyKind.pompom => _pompom(canvas),
      BuddyKind.cat => _cat(canvas),
      BuddyKind.owl => _owl(canvas),
      BuddyKind.bunny => _bunny(canvas),
      BuddyKind.lamb => _lamb(canvas),
      BuddyKind.book => _book(canvas),
    };
    if (_wears(BuddyOutfit.scarf)) _scarf(canvas, neckY, neckWidth);
    if (_wears(BuddyOutfit.medal)) _medal(canvas, neckY);
    if (dirty) {
      _dirt(canvas, hatY);
      canvas.restore();
    }
    if (_wears(BuddyOutfit.crown)) {
      _crown(canvas, hatY);
    } else if (kNewYearTheme) {
      _hat(canvas, hatY);
    }
    if (_reading) _openBook(canvas);
    if (brain.carrying && !_reading) _closedBook(canvas);
    if (_dizzy) _stars(canvas, hatY);
    if (_sulking) _steam(canvas, hatY);
    if (dirty) _flies(canvas, hatY);
    canvas.restore();

    if (_sad && !_aloft && _t % 7 < 3.5) {
      _bookThought(canvas, Offset(size.width - 12, 14));
    }
    if (_asleep) {
      _zzz(canvas, Offset(size.width * 0.74, size.height * 0.36));
    }
  }

  // ── Characters: each returns where its hat sits ──────────────────────────

  double _pompom(Canvas canvas) {
    _feet(canvas, _purple);
    _fur(canvas, 'pompom', const Offset(0, -34), 29, 28, 13, _sunset, 430);
    _eyes(canvas, -38, 11, 8.2);
    _smile(canvas, -27);
    return -62;
  }

  double _cat(Canvas canvas) {
    final wag = math.sin(_t * 3) * 5;
    for (var i = 0; i < 5; i++) {
      _fur(
          canvas,
          'catTail$i',
          Offset(-27 - i * 4.5 + wag * i * 0.18, -16.0 - i * 8),
          8 + i * 0.9,
          8 + i * 0.9,
          7,
          [Color.lerp(_purple, _yellow, i / 4)!],
          46);
    }
    _feet(canvas, _purple);
    _fur(canvas, 'catBody', const Offset(0, -18), 20, 15, 8,
        const [_pink, _purple], 170);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(s * 25, -52)
            ..quadraticBezierTo(s * 27, -78, s * 20, -79)
            ..quadraticBezierTo(s * 11, -73, s * 6, -63)
            ..close(),
          Paint()..color = _yellow);
      canvas.drawPath(
          Path()
            ..moveTo(s * 21, -59)
            ..quadraticBezierTo(s * 22, -71, s * 19, -72)
            ..quadraticBezierTo(s * 14, -68, s * 11, -63)
            ..close(),
          Paint()..color = _pink);
    }
    _fur(canvas, 'catHead', const Offset(0, -46), 27, 20, 10,
        const [_yellow, _peach, _pink], 330);
    _eyes(canvas, -48, 11, 7.6);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(1, -40.5), width: 5.6, height: 4),
        Paint()..color = const Color(0xFFE15185));
    _smile(canvas, -37.5);
    return -65;
  }

  double _owl(Canvas canvas) {
    _feet(canvas, _yellow, gap: 9);
    final flap = brain.mood == BuddyMood.hop || _happy
        ? 0.9 + math.sin(_t * 18) * 0.4
        : 0.25 + math.sin(_t * 3).abs() * 0.2;
    for (final s in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s * 25, -38);
      canvas.rotate(-s * flap);
      _fur(canvas, 'owlWing', const Offset(0, 12), 8, 17, 7,
          const [_pink, _purple], 90);
      canvas.restore();
    }
    _fur(canvas, 'owlBody', const Offset(0, -36), 27, 31, 9,
        const [_purple, _pink, _peach, _yellow], 380);
    for (final s in const [-1.0, 1.0]) {
      _fur(
          canvas, 'owlTuft', Offset(s * 19, -66), 5, 7, 9, const [_purple], 40);
    }
    _fur(canvas, 'owlBelly', const Offset(0, -26), 15, 15, 6,
        const [Color(0xFFFFE2B4)], 120);
    _eyes(canvas, -46, 12, 8.6, blush: false);
    final frame = Paint()
      ..color = const Color(0xFFFFE9C4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawCircle(const Offset(-11, -46), 11, frame);
    canvas.drawCircle(const Offset(13, -46), 11, frame);
    canvas.drawPath(
        Path()
          ..moveTo(-3, -38)
          ..lineTo(5, -38)
          ..lineTo(1, -31)
          ..close(),
        Paint()..color = const Color(0xFFFF9A3D));
    return -67;
  }

  double _bunny(Canvas canvas) {
    _fur(canvas, 'bunnyTail', const Offset(-24, -15), 7, 7, 7,
        const [Color(0xFFFFE8D6)], 60);
    _feet(canvas, _pink);
    for (final s in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s * 10, -62);
      canvas.rotate(s * (_asleep ? 0.9 : 0.16) + math.sin(_t * 2.4 + s) * 0.09);
      _fur(canvas, 'bunnyEar', const Offset(0, -19), 7, 20, 6,
          const [_purple, _pink], 110);
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, -17), width: 6, height: 26),
          Paint()..color = const Color(0xBFFFDCE1));
      canvas.restore();
    }
    _fur(canvas, 'bunnyBody', const Offset(0, -18), 20, 15, 9,
        const [_peach, _pink], 170);
    _fur(canvas, 'bunnyHead', const Offset(0, -46), 25, 20, 10,
        const [_pink, _peach, _yellow], 320);
    _eyes(canvas, -48, 10.5, 7.6);
    _smile(canvas, -38);
    return -64;
  }

  double _lamb(Canvas canvas) {
    _feet(canvas, _navy);
    void curls(int count, double rx, double ry, double cy, double white) {
      for (var i = 0; i < count; i++) {
        final a = i / count * 2 * math.pi;
        final y = cy + math.sin(a) * ry;
        canvas.drawCircle(
            Offset(math.cos(a) * rx, y),
            11 + (i * 7 % 5) * 0.4 + math.sin(_t * 2.5 + i) * 0.8,
            Paint()
              ..color = Color.lerp(
                  _along(_sunset, (y + 58) / 50), Colors.white, white)!);
      }
    }

    curls(17, 24, 20, -34, 0.34);
    curls(9, 11, 9, -35, 0.48);
    for (final s in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s * 19, -42);
      canvas.rotate(s * (0.5 + math.sin(_t * 3) * 0.12));
      canvas.drawOval(
          Rect.fromCenter(center: Offset(s * 4, 0), width: 16, height: 9.2),
          Paint()..color = _pink);
      canvas.restore();
    }
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(1, -36), width: 35, height: 30),
        Paint()..color = const Color(0xFFFFE6CF));
    _eyes(canvas, -38, 7.6, 6.2);
    _smile(canvas, -29.5);
    return -61;
  }

  /// The logo itself: its three lines, with the bookmark for a tail.
  double _book(Canvas canvas) {
    canvas.save();
    canvas.translate(-20, -20);
    canvas.rotate(0.35 + math.sin(_t * 4) * 0.16);
    canvas.drawPath(
        Path()
          ..moveTo(-7, 0)
          ..lineTo(7, 0)
          ..lineTo(7, 23)
          ..lineTo(0, 17)
          ..lineTo(-7, 23)
          ..close(),
        Paint()..color = _purple);
    canvas.restore();
    _feet(canvas, const Color(0xFF7639E6));
    _fur(canvas, 'book3', const Offset(2, -15), 27, 9, 9,
        [Color.lerp(_pink, _purple, 0.8)!], 230);
    _fur(canvas, 'book2', const Offset(0, -32), 26, 10, 9,
        [Color.lerp(_peach, _pink, 0.6)!], 240);
    _fur(canvas, 'book1', const Offset(0, -52), 28, 14, 10,
        [Color.lerp(_yellow, _peach, 0.15)!], 330);
    _eyes(canvas, -54, 11, 7.8);
    _smile(canvas, -44);
    return -66;
  }

  // ── Parts ────────────────────────────────────────────────────────────────

  /// [key] must name exactly one look: the first call decides the image.
  void _fur(Canvas canvas, String key, Offset center, double rx, double ry,
      double length, List<Color> colors, int count) {
    final half = Size(rx + length + 4, ry + length + 4);
    final image =
        _tufts[key] ??= _drawTuft(key, half, rx, ry, length, colors, count);
    canvas.save();
    canvas.translate(center.dx, center.dy + ry);
    canvas.skew(math.sin(_t * 2.6 + center.dy) * 0.035, 0);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(
          -half.width, -half.height - ry, half.width * 2, half.height * 2),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  static ui.Image _drawTuft(String key, Size half, double rx, double ry,
      double length, List<Color> colors, int count) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(_tuftScale)
      ..translate(half.width, half.height);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors.length == 1 ? [...colors, ...colors] : colors,
          ).createShader(Rect.fromLTRB(-rx, -ry, rx, ry)));
    // Outer strands first, so the inner ones lie over their roots.
    final random = math.Random(key.length * 97 + count);
    final reach = [for (var i = 0; i < count; i++) random.nextDouble()]..sort();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    for (final r in reach.reversed) {
      final d = math.sqrt(r);
      final angle = random.nextDouble() * 2 * math.pi;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final root = Offset(dir.dx * rx * d, dir.dy * ry * d);
      final l = length * (0.55 + 0.6 * random.nextDouble()) * (0.45 + 0.55 * d);
      final bend = (random.nextDouble() - 0.5) * 3;
      final tip = root + Offset(dir.dx * l + bend, dir.dy * l * 0.9 + l * 0.22);
      final base = _along(colors, (root.dy + ry) / (2 * ry));
      final shade = random.nextDouble() - 0.42;
      paint.color = Color.lerp(
          base, shade > 0 ? Colors.white : _navy, shade.abs() * 0.38)!;
      final mid = (root + tip) / 2 + Offset(bend * 0.4, -1.5);
      canvas.drawPath(
          Path()
            ..moveTo(root.dx, root.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy),
          paint);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync((half.width * 2 * _tuftScale).ceil(),
        (half.height * 2 * _tuftScale).ceil());
    picture.dispose();
    return image;
  }

  void _feet(Canvas canvas, Color color, {double gap = 11}) {
    final swing = brain.mood == BuddyMood.walk || _aloft
        ? math.sin(_t * (_aloft ? 18 : 11))
        : 0.0;
    for (final s in const [-1.0, 1.0]) {
      final p = swing * s;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(s * gap + p * 4, -3 - math.max(0, p) * 5),
              width: 17,
              height: 10),
          Paint()..color = color);
    }
  }

  void _eyes(Canvas canvas, double y, double gap, double r,
      {bool blush = true}) {
    final closed = _asleep || _t % 3.6 < 0.14;
    final look = _reading
        ? const Offset(0.4, 2)
        : _sulking
            ? const Offset(2.4, 1.2)
            : const Offset(1.2, 0.6);
    for (final s in const [-1.0, 1.0]) {
      final eye = Offset(s * gap + 1, y);
      if (_dizzy) {
        _spiral(canvas, eye, r, s);
      } else if (closed || _happy) {
        canvas.drawArc(
            Rect.fromCircle(center: eye, radius: r * 0.7),
            _happy ? math.pi + 0.3 : 0.3,
            math.pi - 0.6,
            false,
            Paint()
              ..color = _navy
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(eye, r, Paint()..color = Colors.white);
        // Pupils shrink with fright.
        canvas.drawCircle(
            eye + look, r * (_aloft ? 0.45 : 0.72), Paint()..color = _navy);
        final glint = Paint()..color = Colors.white;
        canvas.drawCircle(eye + Offset(r * 0.4, -r * 0.28), r * 0.27, glint);
        canvas.drawCircle(eye + Offset(-r * 0.12, r * 0.4), r * 0.13, glint);
      }
      if (_sulking) {
        // Brows drawn together over half-shut eyes.
        canvas.drawLine(
            eye + Offset(s * r * 1.1, -r * 1.15),
            eye + Offset(-s * r * 0.8, -r * 0.45),
            Paint()
              ..color = _navy
              ..strokeWidth = 3.4
              ..strokeCap = StrokeCap.round);
      }
      if (_sad && brain.neglect >= 2) {
        // Brows raised in the middle, and a tear now and then.
        canvas.drawLine(
            eye + Offset(s * r * 1.1, -r * 0.95),
            eye + Offset(-s * r * 0.5, -r * 1.6),
            Paint()
              ..color = _navy
              ..strokeWidth = 2.6
              ..strokeCap = StrokeCap.round);
        final fall = (_t * 0.5 + (s + 1) * 0.25) % 1;
        canvas.drawOval(
            Rect.fromCenter(
                center: eye + Offset(s * r * 0.6, r + fall * 13),
                width: 4,
                height: 5.6),
            Paint()
              ..color = const Color(0xFF4DB5FF).withValues(alpha: 1 - fall));
      }
      if (blush) {
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(s * (gap + r + 2.5) + 1, y + r + 1),
                width: 9.2,
                height: 5.8),
            Paint()
              ..color =
                  _sulking ? const Color(0xB3FF2D4A) : const Color(0x6BFF5082));
      }
    }
  }

  void _spiral(Canvas canvas, Offset eye, double r, double side) {
    canvas.drawCircle(eye, r, Paint()..color = Colors.white);
    final path = Path();
    for (var i = 0; i <= 26; i++) {
      final a = i / 26 * 4 * math.pi;
      final p =
          eye + Offset.fromDirection(side * a + _t * 6, r * 0.85 * i / 26);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = _navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round);
  }

  /// Stars going round the head.
  void _stars(Canvas canvas, double headY) {
    for (var i = 0; i < 4; i++) {
      final a = _t * 5 + i * math.pi / 2;
      final center = Offset(math.cos(a) * 30, headY - 4 + math.sin(a) * 7);
      final star = Path();
      for (var k = 0; k < 10; k++) {
        final p = center +
            Offset.fromDirection(
                k * math.pi / 5 - math.pi / 2, k.isEven ? 5.5 : 2.4);
        k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(star..close(), Paint()..color = _yellow);
    }
  }

  /// Puffs of anger from both sides of the head.
  void _steam(Canvas canvas, double headY) {
    for (final s in const [-1.0, 1.0]) {
      for (var i = 0; i < 2; i++) {
        final p = (_t * 0.9 + i * 0.5) % 1;
        canvas.drawCircle(
            Offset(s * (27 + p * 13), headY + 12 - p * 12),
            2.5 + p * 4,
            Paint()..color = Colors.white.withValues(alpha: 0.75 * (1 - p)));
      }
    }
  }

  void _smile(Canvas canvas, double y) {
    if (_aloft || _dizzy) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(1, y + 1), width: 6, height: 7),
          Paint()..color = _navy);
      return;
    }
    if (_sulking || _sad) {
      canvas.drawArc(
          Rect.fromCenter(center: Offset(1, y + 3), width: 10, height: 8),
          math.pi + 0.3,
          math.pi - 0.6,
          false,
          Paint()
            ..color = _navy
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round);
      return;
    }
    if (_happy) {
      canvas.drawArc(
          Rect.fromCenter(center: Offset(1, y - 1), width: 9, height: 10),
          0,
          math.pi,
          true,
          Paint()..color = _navy);
      return;
    }
    final paint = Paint()
      ..color = _navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final x in const [-1.0, 3.0]) {
      canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: 2), 0,
          math.pi, false, paint);
    }
  }

  void _hat(Canvas canvas, double y) {
    canvas.save();
    canvas.translate(0, y);
    canvas.drawPath(
        Path()
          ..moveTo(-15, 0)
          ..quadraticBezierTo(-7, -17, -20, -10)
          ..quadraticBezierTo(5, -23, 15, 0)
          ..close(),
        Paint()..color = const Color(0xFFE53950));
    final white = Paint()..color = Colors.white;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTRB(-18, -3, 18, 3.5), const Radius.circular(3.2)),
        white);
    canvas.drawCircle(const Offset(-20, -9), 4.2, white);
    canvas.restore();
  }

  void _cape(Canvas canvas, double y, double w) {
    final sway = math.sin(_t * 2.2) * 3;
    canvas.drawPath(
        Path()
          ..moveTo(-w, y - 3)
          ..quadraticBezierTo(-w - 20, y + 10, -w - 15 + sway, -2)
          ..lineTo(w + 15 + sway, -2)
          ..quadraticBezierTo(w + 20, y + 10, w, y - 3)
          ..close(),
        Paint()..color = const Color(0xFF2F6BFF));
  }

  void _scarf(Canvas canvas, double y, double w) {
    final red = Paint()..color = const Color(0xFFE53950);
    canvas.drawPath(
        Path()
          ..moveTo(-w, y - 4)
          ..quadraticBezierTo(0, y + 5, w, y - 4)
          ..lineTo(w, y + 3)
          ..quadraticBezierTo(0, y + 13, -w, y + 3)
          ..close(),
        red);
    canvas.save();
    canvas.translate(-w * 0.55, y + 3);
    canvas.rotate(0.12 + math.sin(_t * 2.6) * 0.08);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.5, 0, 9, 17), const Radius.circular(2.5)),
        red);
    canvas.drawRect(
        const Rect.fromLTWH(-4.5, 10, 9, 3), Paint()..color = Colors.white);
    canvas.restore();
  }

  void _medal(Canvas canvas, double y) {
    final center = Offset(6, y + 13);
    canvas.drawCircle(center, 6, Paint()..color = const Color(0xFFD98A00));
    canvas.drawCircle(center, 4.6, Paint()..color = const Color(0xFFFFCB3D));
    canvas.drawCircle(center + const Offset(-1.4, -1.4), 1.3,
        Paint()..color = const Color(0xCCFFFFFF));
  }

  void _crown(Canvas canvas, double y) {
    canvas.drawPath(
        Path()
          ..moveTo(-14, y + 3)
          ..lineTo(-16, y - 12)
          ..lineTo(-7, y - 5)
          ..lineTo(0, y - 16)
          ..lineTo(7, y - 5)
          ..lineTo(16, y - 12)
          ..lineTo(14, y + 3)
          ..close(),
        Paint()..color = const Color(0xFFFFC21F));
    canvas.drawRect(Rect.fromLTRB(-14, y, 14, y + 3),
        Paint()..color = const Color(0xFFD98A00));
    for (final (x, color) in const [
      (-8.0, _pink),
      (0.0, _purple),
      (8.0, _pink)
    ]) {
      canvas.drawCircle(Offset(x, y - 2.5), 2, Paint()..color = color);
    }
  }

  /// Dulls everything drawn so far and splashes mud on it, eyes left clear.
  void _dirt(Canvas canvas, double headY) {
    canvas.drawRect(
        const Rect.fromLTRB(-70, -120, 70, 10),
        Paint()
          ..color = const Color(0x52584632)
          ..blendMode = BlendMode.srcATop);
    final mud = Paint()
      ..color = const Color(0xB3503A22)
      ..blendMode = BlendMode.srcATop;
    for (final (x, up, r) in const [
      (-17.0, 0.93, 6.0),
      (9.0, 0.97, 4.5),
      (-24.0, 0.34, 7.5),
      (21.0, 0.42, 6.0),
      (10.0, 0.14, 8.0),
      (-9.0, 0.17, 5.0),
      (27.0, 0.72, 4.0),
    ]) {
      final at = Offset(x, headY * up);
      canvas.drawOval(
          Rect.fromCenter(center: at, width: r * 2.3, height: r * 1.7), mud);
      canvas.drawCircle(at + Offset(r * 1.4, r * 0.9), r * 0.35, mud);
    }
  }

  void _flies(Canvas canvas, double headY) {
    for (var i = 0; i < 3; i++) {
      final a = _t * (2.4 + i * 0.5) + i * 2.1;
      final at = Offset(math.cos(a) * 33,
          headY + 4 + math.sin(a * 1.7) * 11 + math.sin(_t * 23 + i));
      final wing = Paint()..color = const Color(0xB3FFFFFF);
      canvas.drawCircle(at + const Offset(-1.6, -1.6), 1.7, wing);
      canvas.drawCircle(at + const Offset(1.6, -1.6), 1.7, wing);
      canvas.drawCircle(at, 1.7, Paint()..color = _navy);
    }
  }

  /// What it is hungry for.
  void _bookThought(Canvas canvas, Offset at) {
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(at, 11, white);
    canvas.drawCircle(at + const Offset(-9, 11), 2.6, white);
    canvas.drawCircle(at + const Offset(-12, 16), 1.6, white);
    paintBuddyBook(
        canvas, Rect.fromCenter(center: at, width: 10, height: 13), _purple);
  }

  void _closedBook(Canvas canvas) {
    final showing = brain.mood == BuddyMood.show;
    canvas.save();
    canvas.translate(16, showing ? -24 + math.sin(_t * 4) * 2 : -16);
    canvas.rotate(showing ? 0.12 : -0.15);
    paintBuddyBook(canvas, const Rect.fromLTRB(-9, -13, 9, 13), _pink);
    canvas.restore();
  }

  void _openBook(Canvas canvas) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTRB(-19, -27, 21, -5), const Radius.circular(3)),
        Paint()..color = _navy);
    final page = Paint()..color = const Color(0xFFFFF7EA);
    canvas.drawRect(const Rect.fromLTRB(-17, -25, 0.4, -7), page);
    canvas.drawRect(const Rect.fromLTRB(1.6, -25, 19, -7), page);
    // One page turning over, every couple of seconds.
    final turn = ((_t % 2.2) / 0.6).clamp(0.0, 1.0);
    if (turn < 1) {
      final edge = 1 + 18 * math.cos(turn * math.pi);
      canvas.drawPath(
          Path()
            ..moveTo(1, -25)
            ..lineTo(edge, -29)
            ..lineTo(edge, -11)
            ..lineTo(1, -7)
            ..close(),
          Paint()..color = const Color(0xFFFFE3C2));
    }
  }

  void _zzz(Canvas canvas, Offset origin) {
    for (var i = 0; i < 2; i++) {
      final p = (_t * 0.45 + i * 0.5) % 1;
      final s = 4 + p * 4;
      final o = origin + Offset(p * 10, -p * 14);
      canvas.drawPath(
          Path()
            ..moveTo(o.dx, o.dy - s)
            ..relativeLineTo(s, 0)
            ..relativeLineTo(-s, s)
            ..relativeLineTo(s, 0),
          Paint()
            ..color = _purple.withValues(alpha: math.sin(p * math.pi))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(BuddyPainter old) => old.kind != kind;
}
