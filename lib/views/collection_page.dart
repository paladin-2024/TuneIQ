import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/name_dialog.dart';
import '../widgets/record_cover.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/song_tile.dart';
import '../widgets/spotify_button.dart';

/// A mix or a genre.
class CollectionPage extends StatefulWidget {
  final String title;
  final Future<Listing> Function() load;

  /// Whether it is one of the user's mixes, which can be deleted.
  final bool _mix;

  /// One of today's mixes, which goes tomorrow unless the user keeps it.
  final Mix? _daily;

  const CollectionPage({super.key, required this.title, required this.load})
    : _mix = false,
      _daily = null;

  /// Makes a mix from artists and songs, and keeps it.
  CollectionPage.mix(
    this.title, {
    super.key,
    List<Artist> artists = const [],
    List<Song> songs = const [],
  }) : _mix = true,
       _daily = null,
       load = (() async {
         final made = await api.mix(
           artists: artists.map((a) => a.id),
           songs: songs.map((s) => s.id),
         );
         if (made.songs.isNotEmpty) {
           library.keepMix((
             title: title,
             songs: made.songs,
             seeds: [
               for (final a in artists)
                 Vote(artistId: a.id, artist: a.name, value: Vote.mixed),
               for (final s in songs) Vote.song(s, Vote.mixed),
             ],
           ));
         }
         return made;
       });

  CollectionPage.kept(Mix mix, {super.key})
    : title = mix.title,
      _mix = true,
      _daily = null,
      load = (() async => (artists: <Artist>[], songs: mix.songs));

  CollectionPage.daily(Mix mix, {super.key})
    : title = mix.title,
      _mix = true,
      _daily = mix,
      load = (() async => (artists: <Artist>[], songs: mix.songs));

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  late String _title = widget.title;

  Future<void> _rename() async {
    final name = await askName(
      context,
      title: 'Rename this mix',
      suggestion: _title,
      action: 'Save',
    );
    if (name == null || name == _title || !mounted) return;
    final before = _title;
    setState(() => _title = library.freeTitle(name));
    library.renameMix(before, _title);
  }

  void _keep(Mix mix) {
    library.keepMix(mix);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Kept in Your mixes')));
  }

  void _delete(Mix mix) {
    final messenger = ScaffoldMessenger.of(context);
    library.dropMix(mix.title);
    Navigator.pop(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: const Text('Mix deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => library.keepMix(mix),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      leading: const RoundBackButton(),
      actions: [
        if (widget._mix)
          ListenableBuilder(
            listenable: library,
            builder: (context, _) {
              final mix = library.mixes
                  .where((m) => m.title == _title)
                  .firstOrNull;
              if (mix == null) {
                final daily = widget._daily;
                return daily == null
                    ? const SizedBox()
                    : Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: FilledButton(
                          onPressed: () => _keep(daily),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(64, 48),
                          ),
                          child: const Text('Keep'),
                        ),
                      );
              }
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  spacing: 8,
                  children: [
                    RoundButton(
                      label: 'Rename this mix',
                      icon: HugeIcons.strokeRoundedPencilEdit02,
                      onPressed: _rename,
                    ),
                    RoundButton(
                      label: 'Delete this mix',
                      icon: HugeIcons.strokeRoundedDelete02,
                      onPressed: () => _delete(mix),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    ),
    body: Loader(
      load: widget.load,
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
            SliverToBoxAdapter(child: _Header(_title, songs)),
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
                            Text(
                              title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: display(30),
                            ),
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
