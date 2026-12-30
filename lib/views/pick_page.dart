import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../constants.dart';
import '../library.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/name_dialog.dart';
import '../widgets/skeleton.dart';
import 'collection_page.dart';
import 'search_page.dart';

/// Lets the user choose artists and songs, then opens the playlist made from
/// them.
Future<void> makeMix(BuildContext context) async {
  final mix = await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<CollectionPage>(
      fullscreenDialog: true,
      builder: (_) => const PickPage(mix: true),
    ),
  );
  if (mix == null || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => mix));
}

/// Where the user tells the app what they love, or what to make a [mix] from.
class PickPage extends StatefulWidget {
  final bool mix;

  const PickPage({super.key, this.mix = false});

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  late final _artists = [if (!widget.mix) ...library.artists];
  late final _songs = [if (!widget.mix) ...library.pickedSongs];
  String _query = '';
  String _genre = 'popular';
  bool _showSongs = false;

  int get _count => _artists.length + _songs.length;

  bool _has(Object pick) => switch (pick) {
    Artist(:final id) => _artists.any((a) => a.id == id),
    Song(:final id) => _songs.any((s) => s.id == id),
    _ => false,
  };

  void _toggle(Object pick) {
    HapticFeedback.selectionClick();
    final picked = _has(pick);
    if (!picked && _count == maxPicks) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('That’s $maxPicks. Tap one below to take it out.'),
          ),
        );
      return;
    }
    setState(() {
      switch (pick) {
        case Artist(:final id) when picked:
          _artists.removeWhere((a) => a.id == id);
        case Song(:final id) when picked:
          _songs.removeWhere((s) => s.id == id);
        case Artist():
          _artists.add(pick);
        case Song():
          _songs.add(pick);
      }
    });
  }

  Future<void> _done() async {
    if (widget.mix) {
      final names = [
        for (final a in _artists) a.name,
        for (final s in _songs) s.title,
      ];
      final last = names.removeLast();
      final name = await askName(
        context,
        title: 'Name your mix',
        suggestion: names.isEmpty
            ? '$last mix'
            : '${names.join(', ')} and $last',
        action: 'Make mix',
      );
      if (name == null || !mounted) return;
      Navigator.pop(
        context,
        CollectionPage.mix(
          library.freeTitle(name),
          artists: [for (final a in _artists) a.id],
          songs: [for (final s in _songs) s.id],
        ),
      );
      return;
    }
    if (Navigator.canPop(context)) Navigator.pop(context);
    library.pick(_artists, _songs);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.mix ? 'Make a mix' : 'What do you listen to?',
                      style: display(29),
                    ),
                  ),
                  if (Navigator.canPop(context))
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: HugeIcon(
                        icon: HugeIcons.strokeRoundedCancel01,
                        color: colors.onSurface,
                      ),
                    )
                  else
                    const SizedBox(height: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.mix
                        ? 'Pick up to $maxPicks artists or songs, and get a '
                              'playlist made from them.'
                        : 'Pick up to $maxPicks artists or songs you love. '
                              'They shape your playlists too.',
                    style: TextStyle(
                      fontSize: 16,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SearchField(
                    hint: 'Any artist or song',
                    onChanged: (query) => setState(() => _query = query),
                  ),
                  // A search shows both.
                  if (_query.isEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('Artists')),
                          ButtonSegment(value: true, label: Text('Songs')),
                        ],
                        selected: {_showSongs},
                        onSelectionChanged: (value) =>
                            setState(() => _showSongs = value.single),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_query.isEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final (id, label) in [
                      ('popular', 'Popular'),
                      for (final g in genres) (g.id, g.label),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _genre == id,
                        onSelected: (_) => setState(() => _genre = id),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: Loader(
                key: ValueKey((_query, _genre)),
                load: () =>
                    _query.isEmpty ? api.genre(_genre) : api.search(_query),
                skeleton: _query.isNotEmpty
                    ? const Skeleton.results()
                    : _showSongs
                    ? const Skeleton.songs()
                    : const ArtistGridSkeleton(),
                builder: (data, _) => _query.isNotEmpty
                    ? _results(data)
                    : _showSongs
                    ? _songList(data.songs)
                    : _grid(data.artists),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bar(colors),
    );
  }

  Widget _grid(List<Artist> artists) => GridView.builder(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    gridDelegate: ArtistAvatar.grid(context),
    itemCount: artists.length,
    itemBuilder: (context, i) => ArtistAvatar(
      artists[i],
      size: 140,
      selected: _has(artists[i]),
      onTap: () => _toggle(artists[i]),
    ),
  );

  Widget _results(Listing data) => data.artists.isEmpty && data.songs.isEmpty
      ? Message(
          icon: 'zoom',
          title: 'No match for “$_query”',
          text: 'Check the spelling, or browse by genre.',
        )
      : _songList(
          data.songs,
          above: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              spacing: 16,
              children: [
                for (final artist in data.artists)
                  ArtistAvatar(
                    artist,
                    size: 92,
                    selected: _has(artist),
                    onTap: () => _toggle(artist),
                  ),
              ],
            ),
          ),
        );

  Widget _songList(List<Song> songs, {Widget? above}) => ListView.builder(
    padding: const EdgeInsets.only(bottom: 24),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    itemCount: songs.length + 1,
    itemBuilder: (context, i) {
      if (i == 0) return above ?? const SizedBox();
      final song = songs[i - 1], picked = _has(song);
      final colors = Theme.of(context).colorScheme;
      return Semantics(
        selected: picked,
        button: true,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          onTap: () => _toggle(song),
          leading: Artwork(song.cover, size: 52),
          title: Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            song.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
          ),
          trailing: picked
              ? const PickedBadge()
              : HugeIcon(
                  icon: HugeIcons.strokeRoundedAdd01,
                  color: colors.onSurfaceVariant,
                ),
        ),
      );
    },
  );

  Widget _bar(ColorScheme colors) {
    Widget thumbnail(Object pick, String name, String image, double radius) =>
        IconButton(
          tooltip: 'Take out $name',
          padding: const EdgeInsets.all(4),
          onPressed: () => _toggle(pick),
          icon: Artwork(image, size: 40, radius: radius),
        );
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: _count == 0
                    ? Text(
                        'Nothing picked yet',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final a in _artists)
                              thumbnail(a, a.name, a.photo, 20),
                            for (final s in _songs)
                              thumbnail(s, s.title, s.cover, 6),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _count == 0 ? null : _done,
                child: Text(widget.mix ? 'Make mix' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
