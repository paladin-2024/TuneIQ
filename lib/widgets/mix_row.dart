import 'package:flutter/material.dart';

import '../library.dart';
import '../models.dart';
import '../views/collection_page.dart';
import 'artist_avatar.dart';
import 'artwork.dart';
import 'skeleton.dart';

/// The mixes the user made; nothing before the first one.
class MixRow extends StatelessWidget {
  const MixRow({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => library.mixes.isEmpty
        ? const SizedBox()
        : _Row('Your mixes', [
            for (final mix in library.mixes)
              _MixTile(mix, () => CollectionPage.kept(mix)),
          ]),
  );
}

/// The app's mixes for today; nothing when they could not be made.
class DailyMixes extends StatelessWidget {
  /// Whether they are being made.
  final bool busy;

  const DailyMixes({super.key, required this.busy});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => switch (library.daily) {
      null when busy => Semantics(
        label: 'Making today’s mixes',
        child: const _Row('Made for today', [
          _MixBone(),
          _MixBone(),
          _MixBone(),
        ]),
      ),
      null || [] => const SizedBox(),
      final mixes => _Row('Made for today', [
        for (final mix in mixes) _MixTile(mix, () => CollectionPage.daily(mix)),
      ]),
    },
  );
}

class _Row extends StatelessWidget {
  final String title;
  final List<Widget> tiles;

  const _Row(this.title, this.tiles);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionTitle(title),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: tiles,
        ),
      ),
    ],
  );
}

class _MixBone extends StatelessWidget {
  const _MixBone();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Bone(width: _MixTile._size, height: _MixTile._size, radius: 12),
      SizedBox(height: 14),
      Bone(width: 112, height: 14),
      SizedBox(height: 8),
      Bone(width: 60, height: 12),
    ],
  );
}

class _MixTile extends StatelessWidget {
  final Mix mix;
  final Widget Function() page;

  const _MixTile(this.mix, this.page);

  static const _size = 144.0;

  @override
  Widget build(BuildContext context) {
    final covers = {for (final song in mix.songs) song.cover}.take(4).toList();
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => page())),
        child: SizedBox(
          width: _size,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: covers.length < 4
                    ? Artwork(covers.first, size: _size, radius: 0)
                    : Wrap(
                        children: [
                          for (final cover in covers)
                            Artwork(cover, size: _size / 2, radius: 0),
                        ],
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                mix.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${mix.songs.length} songs',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
