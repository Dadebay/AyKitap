import 'package:material_ui/material_ui.dart';

import 'buddy_painter.dart';

/// The bookshelf that slides in at the top left when the buddy wants a book.
/// The buddy stands on the free right end of the board.
class BuddyShelf extends StatelessWidget {
  const BuddyShelf({super.key, required this.taken});

  /// The buddy has its book: the last one is gone from the row.
  final bool taken;

  static const size = Size(158, 74);

  /// Top of the board, from the top of the widget.
  static const boardY = 60.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: CustomPaint(size: size, painter: _ShelfPainter(taken)));
}

class _ShelfPainter extends CustomPainter {
  const _ShelfPainter(this.taken);
  final bool taken;

  // Width, height and colour of each spine, from the screen edge inwards.
  static const _spines = [
    (13.0, 50.0, Color(0xFF8F52FF)),
    (10.0, 42.0, Color(0xFFFFD07A)),
    (14.0, 54.0, Color(0xFFFF6FA3)),
    (11.0, 46.0, Color(0xFF4A63D8)),
    (12.0, 40.0, Color(0xFFFFB077)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    var x = 6.0;
    for (final (width, height, color) in _spines) {
      final spine = Rect.fromLTWH(x, BuddyShelf.boardY - height, width, height);
      canvas.drawRRect(RRect.fromRectAndRadius(spine, const Radius.circular(2)),
          Paint()..color = color);
      final band = Paint()..color = const Color(0x99FFFFFF);
      canvas.drawRect(Rect.fromLTWH(x + 2, spine.top + 7, width - 4, 2), band);
      canvas.drawRect(
          Rect.fromLTWH(x + 2, spine.bottom - 9, width - 4, 2), band);
      x += width + 1;
    }
    if (!taken) {
      paintBuddyBook(
          canvas,
          Rect.fromLTWH(x + 1, BuddyShelf.boardY - 26, 18, 26),
          const Color(0xFFFF6FA3));
    }
    canvas.drawRRect(
        RRect.fromRectAndCorners(
            Rect.fromLTRB(0, BuddyShelf.boardY, size.width, 68),
            topRight: const Radius.circular(4),
            bottomRight: const Radius.circular(4)),
        Paint()..color = const Color(0xFFC98A4B));
    canvas.drawRect(Rect.fromLTRB(0, 66, size.width - 3, 68),
        Paint()..color = const Color(0xFF9A6431));
  }

  @override
  bool shouldRepaint(_ShelfPainter old) => old.taken != taken;
}

/// The bed that slides in at the bottom left at nap time. Drawn in two
/// halves, so that the buddy lies between the pillow and the blanket.
class BuddyBed extends StatelessWidget {
  const BuddyBed({super.key, required this.blanket});

  /// The front half: blanket, foot board and legs.
  final bool blanket;

  static const size = Size(124, 66);

  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: ExcludeSemantics(
          child: CustomPaint(size: size, painter: _BedPainter(blanket))));
}

class _BedPainter extends CustomPainter {
  const _BedPainter(this.blanket);
  final bool blanket;

  static const _wood = Color(0xFFC98A4B);
  static const _darkWood = Color(0xFF9A6431);

  @override
  void paint(Canvas canvas, Size size) {
    void box(double l, double t, double r, double b, double radius, Color c) =>
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTRB(l, t, r, b), Radius.circular(radius)),
            Paint()..color = c);

    if (!blanket) {
      box(4, 4, 14, 66, 5, _darkWood); // head board
      box(10, 38, 112, 54, 5, const Color(0xFFF3ECFF)); // mattress
      canvas.save();
      canvas.translate(28, 32);
      canvas.rotate(-0.35);
      box(-15, -11, 15, 11, 9, Colors.white); // pillow
      canvas.restore();
      return;
    }
    const cover = Rect.fromLTRB(34, 26, 114, 54);
    canvas.drawPath(
        Path()
          ..moveTo(36, 54)
          ..quadraticBezierTo(32, 40, 42, 32)
          ..quadraticBezierTo(62, 22, 84, 30)
          ..quadraticBezierTo(112, 34, 114, 54)
          ..close(),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF8F52FF), Color(0xFF4A63D8)],
          ).createShader(cover));
    // The turned-down edge.
    canvas.drawPath(
        Path()
          ..moveTo(38, 53)
          ..quadraticBezierTo(35, 41, 45, 33),
        Paint()
          ..color = const Color(0xFFFFD07A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round);
    final dot = Paint()..color = const Color(0x73FFFFFF);
    for (final spot in const [
      Offset(60, 36),
      Offset(76, 45),
      Offset(92, 38),
      Offset(58, 48),
      Offset(103, 48),
    ]) {
      canvas.drawCircle(spot, 2.2, dot);
    }
    box(6, 52, 118, 59, 3, _wood); // frame
    box(110, 34, 119, 66, 4, _darkWood); // foot board
  }

  @override
  bool shouldRepaint(_BedPainter old) => false;
}
