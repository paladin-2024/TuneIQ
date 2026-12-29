import 'dart:math';

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

const skyColor = Color(0xFF101114);
const _star = Color(0xFFEDEDEE);

/// Artists as stars: those loved by the same people are close, better known ones
/// are bigger, and the ones this user should love are gold. Lines join the
/// artists they already love, like a constellation.
class SkyPainter extends CustomPainter {
  final Sky sky;
  final Set<String> loved;

  /// Where the map is: [zoom] 1 fits all of it, [centre] is the map's own place
  /// in the middle of the screen.
  final double zoom;
  final Offset? centre;
  final Star? selected;

  /// Names take room: only the full map has them.
  final bool names;

  const SkyPainter(
    this.sky, {
    required this.loved,
    this.zoom = 1.6,
    this.centre,
    this.selected,
    this.names = false,
  });

  static double scale(Size size, double zoom) =>
      size.shortestSide * 0.48 * zoom;

  Offset get _middle => centre ?? sky.you?.place ?? Offset.zero;

  Offset _onScreen(Offset place, Size size) =>
      size.center(Offset.zero) + (place - _middle) * scale(size, zoom);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final area = (Offset.zero & size).inflate(24);
    final mine = [
      for (final star in sky.stars)
        if (loved.contains(star.artist)) star,
    ];
    _drawLines(canvas, size, mine);

    final paint = Paint();
    final grow = pow(zoom, 0.35).toDouble();
    for (final star in sky.stars) {
      final at = _onScreen(star.place, size);
      if (!area.contains(at)) continue;
      final own = loved.contains(star.artist);
      final radius = (0.9 + 3.4 * sqrt(star.known)) * grow;
      final warmth = ((star.match - 50) / 40).clamp(0.0, 1.0);
      final color = own ? gold : Color.lerp(_star, gold, warmth)!;
      if (own || warmth > 0.6) {
        canvas.drawCircle(
          at,
          radius * 3.2,
          paint..color = gold.withValues(alpha: own ? 0.22 : 0.1),
        );
      }
      canvas.drawCircle(
        at,
        own ? radius * 1.3 : radius,
        paint
          ..color = color.withValues(
            alpha: own
                ? 1
                : (0.35 + 0.65 * max(star.known * 2, warmth)).clamp(0, 1),
          ),
      );
    }
    if (sky.you case final you?) _drawYou(canvas, _onScreen(you.place, size));
    if (selected case final star?) {
      canvas.drawCircle(
        _onScreen(star.place, size),
        16,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = _star,
      );
    }
    if (names) _drawNames(canvas, size);
  }

  /// The shortest lines that join all of [stars].
  void _drawLines(Canvas canvas, Size size, List<Star> stars) {
    if (stars.length < 2) return;
    final line = Paint()
      ..strokeWidth = 1.2
      ..color = gold.withValues(alpha: 0.45);
    final joined = [stars.first], rest = stars.skip(1).toList();
    while (rest.isNotEmpty) {
      var from = joined.first, to = rest.first;
      for (final a in joined) {
        for (final b in rest) {
          if ((a.place - b.place).distanceSquared <
              (from.place - to.place).distanceSquared) {
            (from, to) = (a, b);
          }
        }
      }
      canvas.drawLine(
        _onScreen(from.place, size),
        _onScreen(to.place, size),
        line,
      );
      rest.remove(to);
      joined.add(to);
    }
  }

  /// The logo's record, so nobody takes it for a star.
  void _drawYou(Canvas canvas, Offset at) {
    canvas
      ..drawCircle(at, 24, Paint()..color = gold.withValues(alpha: 0.18))
      ..drawCircle(at, 11, Paint()..color = gold)
      ..drawCircle(at, 4, Paint()..color = skyColor);
  }

  /// The best known first, and only where no other name is.
  void _drawNames(Canvas canvas, Size size) {
    final taken = <Rect>[];
    final you = sky.you == null ? null : _onScreen(sky.you!.place, size);
    if (you != null) {
      taken.add(_write(canvas, 'You', you + const Offset(0, 16), true));
    }
    // Clear of the buttons above and the hint below.
    final area = Rect.fromLTRB(10, 116, size.width - 10, size.height - 96);
    final stars = [
      ?selected,
      ...sky.stars.where((s) => loved.contains(s.artist)),
      ...sky.stars,
    ];
    final done = <String>{};
    for (final star in stars) {
      if (taken.length > 26) break;
      final at = _onScreen(star.place, size);
      if (!area.contains(at) || !done.add(star.artist)) continue;
      final own = loved.contains(star.artist) || star == selected;
      final text = _text(star.artist, own);
      final box = Rect.fromLTWH(
        at.dx - text.width / 2,
        at.dy + 9,
        text.width,
        text.height,
      );
      if (box.left < area.left || box.right > area.right) continue;
      if (taken.any(box.inflate(9).overlaps)) continue;
      text.paint(canvas, box.topLeft);
      taken.add(box);
    }
  }

  Rect _write(Canvas canvas, String words, Offset top, bool bold) {
    final text = _text(words, bold);
    final at = top - Offset(text.width / 2, 0);
    text.paint(canvas, at);
    return at & text.size;
  }

  static TextPainter _text(String words, bool bold) => TextPainter(
    text: TextSpan(
      text: words,
      style: TextStyle(
        fontFamily: 'Archivo',
        fontSize: 13,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: bold ? _star : const Color(0xFFB9BBC1),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 160);

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.sky != sky ||
      old.zoom != zoom ||
      old.centre != centre ||
      old.selected != selected ||
      old.loved != loved;
}
