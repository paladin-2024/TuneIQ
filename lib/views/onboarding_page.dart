import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/cover_wall.dart';
import '../widgets/logo.dart';
import '../widgets/record_cover.dart';

/// A welcome, then three pages that show what the app does with music that is
/// popular right now.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _last = 3;

  final _pages = PageController();
  int _page = 0;

  /// Empty until it loads, and when it cannot: the pages work without.
  Listing _popular = (artists: [], songs: []);

  @override
  void initState() {
    super.initState();
    api
        .genre('popular')
        .then((popular) {
          if (mounted) setState(() => _popular = popular);
        })
        .onError<Exception>((_, _) {});
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    if (page > _last) {
      library.finishOnboarding();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final songs = _popular.songs;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (popped, _) => popped ? null : _go(_page - 1),
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  _Welcome([
                    ...{for (final song in songs) song.cover},
                  ]),
                  _Step(
                    icon: 'mic',
                    title: 'Judge by ear',
                    text:
                        'Hear a few short clips and say what you love. Each '
                        'answer decides the next clip.',
                    picture: songs.isEmpty || _popular.artists.length < 3
                        ? null
                        : _Picks(_popular),
                  ),
                  _Step(
                    icon: 'star',
                    title: 'Get five playlists',
                    text:
                        'Close to your taste, new, unknown, hidden or old. '
                        'They change with every song you judge.',
                    picture: songs.isEmpty
                        ? null
                        : RecordCover(songs[1].cover, size: 270, playing: true),
                  ),
                  _Step(
                    icon: 'heart',
                    title: 'See if it was right',
                    text:
                        'The app says how sure it is of a song, then keeps '
                        'count of how often you agreed.',
                    picture: songs.length < 5
                        ? null
                        : _Saved(songs.sublist(2, 5)),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(
                  children: [
                    SizedBox(
                      height: 48,
                      child: _page == 0
                          ? null
                          : Row(
                              children: [
                                Expanded(child: _Dots(_page - 1, _last)),
                                if (_page < _last)
                                  TextButton(
                                    onPressed: () => _go(_last + 1),
                                    style: TextButton.styleFrom(
                                      foregroundColor: colors.onSurfaceVariant,
                                      minimumSize: const Size(64, 48),
                                    ),
                                    child: const Text('Skip'),
                                  ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => _go(_page + 1),
                        child: Text(
                          _page == 0
                              ? 'Get started'
                              : _page < _last
                              ? 'Next'
                              : library.hasTaste
                              ? 'Open my playlists'
                              : 'Find my taste',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final List<String> covers;

  const _Welcome(this.covers);

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        CoverWall(covers),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.3, 0.64],
              colors: [
                surface.withValues(alpha: 0.35),
                surface.withValues(alpha: 0.1),
                surface,
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    const Logo(size: 44),
                    Text('TuneIQ', style: display(26)),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Playlists that learn what you love', style: display(33)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final String icon;
  final String title;
  final String text;

  /// The 3D [icon] takes its place without a connection.
  final Widget? picture;

  const _Step({
    required this.icon,
    required this.title,
    required this.text,
    required this.picture,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child:
                        picture ??
                        Image.asset('assets/icons3d/$icon.png', width: 200),
                  ),
                ),
              ),
            ),
          ),
          Text(title, style: display(32)),
          const SizedBox(height: 12),
          // Three lines on every page, so the titles stay level.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 17,
                height: 1.4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}

/// The picker in small: two artists and a song chosen.
class _Picks extends StatelessWidget {
  final Listing popular;

  const _Picks(this.popular);

  @override
  Widget build(BuildContext context) => Column(
    spacing: 28,
    children: [
      Row(
        spacing: 16,
        children: [
          for (final (i, artist) in popular.artists.take(3).indexed)
            ArtistAvatar(artist, size: 106, selected: i != 1, onTap: () {}),
        ],
      ),
      _SongCard(popular.songs.first, trailing: const PickedBadge()),
    ],
  );
}

class _Saved extends StatelessWidget {
  final List<Song> songs;

  const _Saved(this.songs);

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (final song in songs)
        _SongCard(
          song,
          trailing: HugeIcon(
            icon: filled(HugeIcons.strokeRoundedFavourite),
            color: Theme.of(context).colorScheme.tertiary,
          ),
        ),
    ],
  );
}

class _SongCard extends StatelessWidget {
  final Song song;
  final Widget trailing;

  const _SongCard(this.song, {required this.trailing});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 350,
      padding: const EdgeInsets.fromLTRB(12, 12, 18, 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        spacing: 14,
        children: [
          Artwork(song.cover, size: 56),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int current;
  final int count;

  const _Dots(this.current, this.count);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Page ${current + 1} of $count',
      child: Row(
        spacing: 8,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: i == current ? 28 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current ? gold : colors.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
