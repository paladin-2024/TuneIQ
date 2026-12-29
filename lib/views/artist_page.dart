import 'package:flutter/material.dart';

import '../api.dart' as api;
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/loader.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/song_tile.dart';
import 'collection_page.dart';

class ArtistPage extends StatelessWidget {
  final int id;

  const ArtistPage(this.id, {super.key});

  static const _topSongs = 6;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Loader(
        load: () => api.artistPage(id),
        skeleton: const Skeleton.artist(),
        builder: (page, _) {
          final (artist, data) = page;
          final songs = data.songs;
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 340,
                backgroundColor: colors.surface,
                surfaceTintColor: Colors.transparent,
                leading: const RoundBackButton(),
                flexibleSpace: FlexibleSpaceBar(
                  background: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.45, 0.98],
                        colors: [
                          colors.surface.withValues(alpha: 0),
                          colors.surface,
                        ],
                      ),
                    ),
                    child: Artwork(artist.photo, radius: 0),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(artist.name, style: display(38)),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      _mixPage(artist.id, artist.name),
                                ),
                              ),
                              child: const Text('Make a mix'),
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (songs.isNotEmpty) PlayAllButton(songs),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: songs.length.clamp(0, _topSongs),
                itemBuilder: (_, i) => SongTile(songs, i),
              ),
              if (data.artists.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: SectionTitle('Similar artists'),
                ),
                SliverToBoxAdapter(child: ArtistRow(data.artists)),
              ],
              if (songs.length > _topSongs) ...[
                const SliverToBoxAdapter(child: SectionTitle('More songs')),
                SliverList.builder(
                  itemCount: songs.length - _topSongs,
                  itemBuilder: (_, i) => SongTile(songs, i + _topSongs),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}

CollectionPage _mixPage(int artistId, String name) => CollectionPage(
  title: '$name mix',
  load: () => api.mix(artists: [artistId]),
);
