import 'package:flutter/material.dart';

import 'artwork.dart';

/// Tilted columns of covers that drift past each other.
class CoverWall extends StatefulWidget {
  static const count = 15;

  /// They move, so a smaller picture does, also on a tablet.
  static String address(String url) => Artwork.address(url, 130);

  final List<String> covers;

  const CoverWall(this.covers, {super.key});

  @override
  State<CoverWall> createState() => _CoverWallState();
}

class _CoverWallState extends State<CoverWall>
    with SingleTickerProviderStateMixin {
  static const _columns = 3, _rows = CoverWall.count ~/ _columns, _gap = 12.0;

  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 50),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _drift.stop() : _drift.repeat();
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  Widget _column(int column, double tile) {
    final height = _rows * (tile + _gap);
    final covers = Column(
      children: [
        // Twice, so the second set takes over as the first leaves.
        for (var i = 0; i < _rows * 2; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: _gap),
            child: Artwork(
              CoverWall.address(
                widget.covers.elementAtOrNull(column * _rows + i % _rows) ?? '',
              ),
              size: tile,
              radius: 10,
            ),
          ),
      ],
    );
    return AnimatedBuilder(
      animation: _drift,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          -height * (column.isEven ? _drift.value : 1 - _drift.value),
        ),
        child: child,
      ),
      child: covers,
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, box) {
          final tile = box.maxWidth * 0.42;
          return Transform.rotate(
            angle: -0.16,
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: Row(
                spacing: _gap,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (var i = 0; i < _columns; i++) _column(i, tile)],
              ),
            ),
          );
        },
      ),
    ),
  );
}
