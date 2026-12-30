import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../library.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/artwork.dart';
import '../widgets/cover_wall.dart';
import '../widgets/logo.dart';
import '../widgets/record_cover.dart';

/// A welcome, then three pages that show what the app does with music that is
/// popular right now.
class OnboardingPage extends StatefulWidget {
  /// Empty until it loads, and when it cannot: the pages work without.
  final Listing popular;

  const OnboardingPage(this.popular, {super.key});

  /// Loads the pictures of [popular] ahead, so they are there when a page
  /// opens. One that fails stays a plain square.
  static Future<void> precache(BuildContext context, Listing popular) {
    final covers = {for (final song in popular.songs) song.cover};
    return Future.wait([
      for (final url in {
        for (final url in covers.take(CoverWall.count)) CoverWall.address(url),
        for (final song in _judged(popular.songs))
          Artwork.address(song.cover, _SongCard.cover),
      })
        if (url.isNotEmpty)
          precacheImage(pictureAt(url), context, onError: (_, _) {}),
    ]);
  }

  static Iterable<Song> _judged(List<Song> songs) => songs.skip(2).take(3);

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _last = 3;

  final _pages = PageController();
  int _page = 0;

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
    final songs = widget.popular.songs;
    final covers = [
      ...{for (final song in songs) song.cover},
    ];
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
                  _Welcome(covers),
                  _Step(
                    icon: 'mic',
                    title: 'Judge by ear',
                    text:
                        'Hear a few short clips and say what you love. Each '
                        'answer decides the next clip.',
                    picture: songs.isEmpty ? null : _Clip(songs.first),
                  ),
                  _Step(
                    icon: 'star',
                    title: 'Get five playlists',
                    text:
                        'Close to your taste, new, unknown, hidden or old. '
                        'They change with every song you judge.',
                    picture: covers.length < 5 ? null : _Crate(covers),
                  ),
                  _Step(
                    icon: 'heart',
                    title: 'See if it was right',
                    text:
                        'The app says how sure it is of a song, then keeps '
                        'count of how often you agreed.',
                    picture: songs.length < 5
                        ? null
                        : _Judged([...OnboardingPage._judged(songs)]),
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
        // Short of the edge, or it shows there as a thin line.
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: CoverWall(covers),
        ),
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
          const SizedBox(height: 16),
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

/// The taste test in small.
class _Clip extends StatelessWidget {
  final Song song;

  const _Clip(this.song);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget answer(
      String label,
      List<List<dynamic>> icon,
      Color back,
      Color on,
    ) => Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: ShapeDecoration(color: back, shape: const StadiumBorder()),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          HugeIcon(icon: icon, color: on, size: 20),
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: on,
            ),
          ),
        ],
      ),
    );
    return Column(
      spacing: 32,
      children: [
        RecordCover(song.cover, size: 240, playing: true),
        Row(
          spacing: 12,
          children: [
            answer(
              'Not for me',
              HugeIcons.strokeRoundedCancel01,
              colors.surfaceContainerHigh,
              colors.onSurface,
            ),
            answer(
              'Love it',
              filled(HugeIcons.strokeRoundedFavourite),
              gold,
              const Color(0xFF1C1D20),
            ),
          ],
        ),
      ],
    );
  }
}

/// Five sleeves, one behind the other.
class _Crate extends StatelessWidget {
  final List<String> covers;

  const _Crate(this.covers);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 340,
    height: 300,
    child: Stack(
      children: [
        for (var i = 4; i >= 0; i--)
          Positioned(
            left: i * 34,
            top: 72 - i * 18,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(color: Color(0x40000000), blurRadius: 14),
                ],
              ),
              child: Artwork(covers[i], size: 200 - i * 4, radius: 6),
            ),
          ),
      ],
    ),
  );
}

/// Predictions the user agreed with, and one they did not.
class _Judged extends StatelessWidget {
  final List<Song> songs;

  const _Judged(this.songs);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      spacing: 12,
      children: [
        for (final (i, match) in [94, 88, 71].indexed)
          _SongCard(
            songs[i],
            '$match% match',
            trailing: HugeIcon(
              icon: filled(
                i == 2
                    ? HugeIcons.strokeRoundedThumbsDown
                    : HugeIcons.strokeRoundedFavourite,
              ),
              color: i == 2 ? colors.onSurfaceVariant : colors.tertiary,
            ),
          ),
      ],
    );
  }
}

class _SongCard extends StatelessWidget {
  final Song song;
  final String text;
  final Widget trailing;

  const _SongCard(this.song, this.text, {required this.trailing});

  static const cover = 56.0;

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
          Artwork(song.cover, size: cover),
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
                  text,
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
