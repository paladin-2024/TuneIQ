import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/record_cover.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/song_tile.dart';
import '../widgets/spotify_button.dart';

/// A mix or a genre.
class CollectionPage extends StatelessWidget {
  final String title;
  final Future<Listing> Function() load;

  const CollectionPage({super.key, required this.title, required this.load});

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      leading: const RoundBackButton(),
    ),
    body: Loader(
      load: load,
      skeleton: const Skeleton.collection(),
      builder: (data, _) {
        final songs = data.songs;
        if (songs.isEmpty) {
          return const Message(
            icon: 'zoom',
            title: 'Nothing here yet',
            text: 'There are no songs to play for this one. Try another.',
          );
        }
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Header(title, songs)),
            if (data.artists.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 16),
                  child: ArtistRow(data.artists),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              sliver: SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) => SongTile(songs, i),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Header extends StatelessWidget {
  final String title;
  final List<Song> songs;

  const _Header(this.title, this.songs);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final current = songs.where((s) => s.id == player.song?.id).firstOrNull;
      final cover = (current ?? songs.first).cover;
      return Stack(
        children: [
          Positioned.fill(child: Backdrop(cover)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RecordCover(
                    cover,
                    size: 190,
                    playing: current != null && player.playing,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            Text(title, style: display(30)),
                            Text('${songs.length} songs'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      PlayAllButton(songs),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: SpotifyButton(name: title, songs: songs),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Plays [songs], or pauses them when they are already on.
class PlayAllButton extends StatelessWidget {
  final List<Song> songs;

  const PlayAllButton(this.songs, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final current = songs.any((s) => s.id == player.song?.id);
      final playing = current && player.playing;
      return IconButton(
        tooltip: playing ? 'Pause' : 'Play all',
        onPressed: () => current ? player.toggle() : player.play(songs),
        style: IconButton.styleFrom(
          backgroundColor: gold,
          fixedSize: const Size.square(64),
        ),
        icon: HugeIcon(
          icon: playing ? pauseIcon : playIcon,
          color: const Color(0xFF1C1D20),
          size: 28,
        ),
      );
    },
  );
}
