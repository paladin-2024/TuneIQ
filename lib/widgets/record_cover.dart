import 'package:flutter/material.dart';

import 'artwork.dart';

/// A cover with its record: it slides out and turns while [playing].
class RecordCover extends StatefulWidget {
  final String url;
  final double size;
  final bool playing;

  const RecordCover(
    this.url, {
    super.key,
    required this.size,
    this.playing = false,
  });

  /// How far the record comes out, as a share of the cover.
  static const reach = 0.3;

  @override
  State<RecordCover> createState() => _RecordCoverState();
}

class _RecordCoverState extends State<RecordCover>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  void _update() {
    if (widget.playing && !MediaQuery.disableAnimationsOf(context)) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(RecordCover old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size, record = size * 0.94;
    final out = widget.playing ? RecordCover.reach : 0.14;
    return SizedBox(
      width: size * (1 + RecordCover.reach),
      height: size,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            left: size * (1 + out) - record,
            top: (size - record) / 2,
            child: RotationTransition(
              turns: _turn,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: const _RecordPainter(),
                  child: SizedBox.square(
                    dimension: record,
                    child: Center(
                      child: Artwork(
                        widget.url,
                        size: record * 0.36,
                        radius: record,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 24,
                  offset: Offset(4, 8),
                ),
              ],
            ),
            child: Artwork(widget.url, size: size, radius: 6),
          ),
        ],
      ),
    );
  }
}

class _RecordPainter extends CustomPainter {
  const _RecordPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero), radius = size.width / 2;
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        // Light catching the grooves: without it a turning record looks still.
        ..shader = const SweepGradient(
          colors: [
            Color(0xFF101113),
            Color(0xFF3A3C41),
            Color(0xFF101113),
            Color(0xFF101113),
            Color(0xFF3A3C41),
            Color(0xFF101113),
          ],
          stops: [0, 0.12, 0.25, 0.5, 0.62, 0.75],
        ).createShader(Rect.fromCircle(center: centre, radius: radius)),
    );
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x66000000);
    for (var r = 0.44; r < 0.97; r += 0.055) {
      canvas.drawCircle(centre, radius * r, groove);
    }
  }

  @override
  bool shouldRepaint(_RecordPainter old) => false;
}
