import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// A record cut by its tonearm, which makes it a Q. The app icons are the same
/// drawing.
class Logo extends StatelessWidget {
  final double size;

  /// How far the record has turned under the tonearm, in turns.
  final double turn;

  const Logo({super.key, required this.size, this.turn = 0});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _LogoPainter(Theme.of(context).colorScheme.onSurface, turn),
  );
}

class _LogoPainter extends CustomPainter {
  final Color record;
  final double turn;

  _LogoPainter(this.record, this.turn);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 370-unit square, the record's centre at (172, 172).
    canvas.scale(size.width / 370);
    const centre = Offset(172, 172);
    const gap = 46.0, outer = 172.0, inner = 62.0;
    final outerHalf = asin(gap / outer), innerHalf = asin(gap / inner);
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(turn * 2 * pi);
    canvas.translate(-centre.dx, -centre.dy);
    canvas.drawPath(
      Path()
        ..arcTo(
          Rect.fromCircle(center: centre, radius: outer),
          pi / 4 + outerHalf,
          2 * (pi - outerHalf),
          true,
        )
        ..arcTo(
          Rect.fromCircle(center: centre, radius: inner),
          pi / 4 - innerHalf,
          -2 * (pi - innerHalf),
          false,
        )
        ..close(),
      Paint()..color = record,
    );
    canvas.restore();
    canvas.drawLine(
      const Offset(216, 216),
      const Offset(346, 346),
      Paint()
        ..color = gold
        ..strokeWidth = 48
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.record != record || old.turn != turn;
}
