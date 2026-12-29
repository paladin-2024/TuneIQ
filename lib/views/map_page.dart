import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/loader.dart';
import '../widgets/sky.dart';
import 'artist_page.dart';

/// The sky of artists: drag, pinch, and tap a star to hear it.
class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) => Theme(
    data: darkTheme,
    child: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: skyColor,
        body: Loader(
          load: () => api.map(library.taste),
          skeleton: const Center(
            child: CircularProgressIndicator(
              color: gold,
              semanticsLabel: 'Loading',
            ),
          ),
          builder: (sky, _) => _Map(sky),
        ),
      ),
    ),
  );
}

class _Map extends StatefulWidget {
  final Sky sky;

  const _Map(this.sky);

  @override
  State<_Map> createState() => _MapState();
}

class _MapState extends State<_Map> {
  static const _home = 2.4;

  final _loved = library.lovedArtists;
  late Offset _centre = widget.sky.you?.place ?? Offset.zero;
  double _zoom = _home;
  double _zoomBefore = _home;
  Star? _selected;
  bool _finding = false;

  void _move(ScaleUpdateDetails details, Size size) => setState(() {
    final focus = details.localFocalPoint - size.center(Offset.zero);
    // What is under the fingers stays under them.
    final under =
        _centre +
        (focus - details.focalPointDelta) / SkyPainter.scale(size, _zoom);
    _zoom = (_zoomBefore * details.scale).clamp(0.9, 14);
    final centre = under - focus / SkyPainter.scale(size, _zoom);
    _centre = Offset(centre.dx.clamp(-1.2, 1.2), centre.dy.clamp(-1.2, 1.2));
  });

  void _tap(Offset at, Size size) {
    final place =
        _centre +
        (at - size.center(Offset.zero)) / SkyPainter.scale(size, _zoom);
    final reach = 32 / SkyPainter.scale(size, _zoom);
    Star? nearest;
    var distance = reach;
    for (final star in widget.sky.stars) {
      final d = (star.place - place).distance;
      if (d < distance) (nearest, distance) = (star, d);
    }
    if (nearest != null) HapticFeedback.selectionClick();
    setState(() => _selected = nearest);
  }

  /// The map knows names only; the catalogue has the artist and the songs.
  Future<void> _find(void Function(Artist artist, List<Song> songs) use) async {
    final name = _selected!.artist;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _finding = true);
    try {
      final found = await api.search(name);
      final artist = found.artists
          .where((a) => a.name.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      if (!mounted) return;
      if (artist == null) {
        messenger.showSnackBar(
          SnackBar(content: Text('Deezer doesn’t have $name')),
        );
      } else {
        use(artist, [...found.songs.where((s) => s.artistId == artist.id)]);
      }
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Can’t reach the music. Try again.')),
      );
    }
    if (mounted) setState(() => _finding = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label:
                  'Map of artists. ${widget.sky.you == null ? '' : 'You are near '
                            '${widget.sky.you!.artist}.'}',
              child: GestureDetector(
                onScaleStart: (_) => _zoomBefore = _zoom,
                onScaleUpdate: (details) => _move(details, size),
                onTapUp: (details) => _tap(details.localPosition, size),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: SkyPainter(
                      widget.sky,
                      loved: _loved,
                      zoom: _zoom,
                      centre: _centre,
                      selected: _selected,
                      names: true,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Round(
                        tooltip: 'Close',
                        icon: HugeIcons.strokeRoundedCancel01,
                        onPressed: () => Navigator.pop(context),
                      ),
                      if (widget.sky.you != null)
                        _Round(
                          tooltip: 'Back to you',
                          icon: HugeIcons.strokeRoundedGps01,
                          onPressed: () => setState(() {
                            _centre = widget.sky.you!.place;
                            _zoom = _home;
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _selected == null
                        ? Text(
                            'Tap a star to hear it. Gold ones fit you.',
                            style: TextStyle(
                              fontSize: 15,
                              color: colors.onSurface,
                            ),
                          )
                        : _panel(_selected!, colors),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _panel(Star star, ColorScheme colors) => Material(
    key: ValueKey(star.artist),
    color: colors.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(20),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  star.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: display(20).copyWith(color: colors.onSurface),
                ),
                Text(
                  _loved.contains(star.artist)
                      ? 'You love them'
                      : library.showsMatch
                      ? '${star.match}% match'
                      : 'Judge a few more songs to see your match',
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Open ${star.artist}',
            onPressed: _finding
                ? null
                : () => _find(
                    (artist, _) => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ArtistPage(artist.id)),
                    ),
                  ),
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedArrowRight02,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Play ${star.artist}',
            onPressed: _finding
                ? null
                : () => _find((_, songs) => player.play(songs)),
            style: IconButton.styleFrom(
              backgroundColor: gold,
              disabledBackgroundColor: gold,
              fixedSize: const Size.square(56),
            ),
            icon: _finding
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: skyColor,
                    ),
                  )
                : HugeIcon(icon: playIcon, color: skyColor, size: 24),
          ),
        ],
      ),
    ),
  );
}

class _Round extends StatelessWidget {
  final String tooltip;
  final List<List<dynamic>> icon;
  final VoidCallback onPressed;

  const _Round({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: darkTheme.colorScheme.surfaceContainerHigh,
      fixedSize: const Size.square(48),
    ),
    icon: HugeIcon(icon: icon, color: darkTheme.colorScheme.onSurface),
  );
}
