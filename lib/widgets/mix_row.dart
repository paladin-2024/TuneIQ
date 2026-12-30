import 'package:flutter/material.dart';

import '../library.dart';
import '../models.dart';
import '../views/collection_page.dart';
import 'artist_avatar.dart';
import 'artwork.dart';

/// The mixes the user made; nothing before the first one.
class MixRow extends StatelessWidget {
  const MixRow({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => library.mixes.isEmpty
        ? const SizedBox()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Your mixes'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [for (final mix in library.mixes) _MixTile(mix)],
                ),
              ),
            ],
          ),
  );
}

class _MixTile extends StatelessWidget {
  final Mix mix;

  const _MixTile(this.mix);

  static const _size = 144.0;

  @override
  Widget build(BuildContext context) {
    final covers = {for (final song in mix.songs) song.cover}.take(4).toList();
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CollectionPage.kept(mix)),
        ),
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
