import 'package:flutter/material.dart';

import '../theme.dart';
import 'logo.dart';
import 'podcast_tile.dart';
import 'record_cover.dart';

/// Grey shapes where the content will be. One per kind of page, with the same
/// sizes as the page, so nothing jumps when it loads.
class Skeleton extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;

  const Skeleton(this.children, {super.key, this.padding = EdgeInsets.zero});

  /// Rows of songs.
  const Skeleton.songs({super.key})
    : children = const [_Songs(9)],
      padding = EdgeInsets.zero;

  /// Search results: a row of artists above the songs.
  const Skeleton.results({super.key})
    : children = const [SizedBox(height: 12), _Artists(), _Songs(7)],
      padding = EdgeInsets.zero;

  /// A cover with its title and button, then songs.
  const Skeleton.collection({super.key})
    : children = const [
        Bone(width: 190, height: 190, radius: 6),
        SizedBox(height: 20),
        _TitleAndPlay(),
        SizedBox(height: 16),
        Bone(height: 52, radius: 26),
        SizedBox(height: 20),
        _Songs(5, inset: 0),
      ],
      padding = const EdgeInsets.fromLTRB(20, 56, 20, 0);

  /// A photo across the page, the name, then songs.
  const Skeleton.artist({super.key})
    : children = const [
        Bone(height: 340, radius: 0),
        SizedBox(height: 16),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: _TitleAndPlay(),
        ),
        SizedBox(height: 16),
        _Songs(6),
      ],
      padding = EdgeInsets.zero;

  /// The crate: a sleeve, the edge of the next one, then the front one's songs.
  const Skeleton.home({super.key})
    : children = const [
        _Brand(),
        SizedBox(height: 20),
        _Sleeves(),
        SizedBox(height: 24),
        _TitleAndPlay(),
        SizedBox(height: 24),
        _Songs(5, inset: 0),
      ],
      padding = const EdgeInsets.fromLTRB(20, 12, 20, 0);

  /// A cover, the name and the follow button, then episodes.
  const Skeleton.podcast({super.key})
    : children = const [
        Bone(width: 168, height: 168, radius: 16),
        SizedBox(height: 20),
        Bone(width: 220, height: 30),
        SizedBox(height: 10),
        Bone(width: 140, height: 16),
        SizedBox(height: 20),
        Bone(width: 104, height: 52, radius: 26),
        SizedBox(height: 14),
        _Episodes(5),
      ],
      padding = const EdgeInsets.fromLTRB(20, 56, 20, 0);

  /// A clip of the taste test.
  const Skeleton.clip({super.key})
    : children = const [
        SizedBox(height: 40),
        _Sleeves(next: false),
        SizedBox(height: 40),
        Bone(width: 220, height: 28),
        SizedBox(height: 12),
        Bone(width: 130, height: 18),
      ],
      padding = EdgeInsets.zero;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: SafeArea(
      top: padding.top > 0,
      bottom: false,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ),
  );
}

class Bone extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const Bone({super.key, this.width, this.height, this.radius = 8});

  @override
  Widget build(BuildContext context) => Container(
    width: width ?? double.infinity,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class _TitleAndPlay extends StatelessWidget {
  const _TitleAndPlay();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [Bone(width: 190, height: 32), Bone(width: 130, height: 14)],
      ),
      Bone(width: 64, height: 64, radius: 32),
    ],
  );
}

/// As tall and as far apart as a `SongTile`.
class _Songs extends StatelessWidget {
  final int count;
  final double inset;

  const _Songs(this.count, {this.inset = 20});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++)
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 10, inset, 10),
          child: Row(
            children: [
              const Bone(width: 52, height: 52),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Bone(width: 170 - i % 3 * 30, height: 14),
                  const Bone(width: 96, height: 12),
                ],
              ),
            ],
          ),
        ),
    ],
  );
}

/// As tall and as far apart as an `EpisodeTile`.
class _Episodes extends StatelessWidget {
  final int count;

  const _Episodes(this.count);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 9,
                  children: [
                    Bone(width: 230 - i % 3 * 30, height: 16),
                    const Bone(height: 12),
                    const Bone(width: 200, height: 12),
                    const Bone(width: 110, height: 11),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              const Bone(width: 44, height: 44, radius: 22),
            ],
          ),
        ),
    ],
  );
}

class _Artists extends StatelessWidget {
  const _Artists();

  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: NeverScrollableScrollPhysics(),
    padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Row(
      spacing: 16,
      children: [
        _Artist(92),
        _Artist(92),
        _Artist(92),
        _Artist(92),
        _Artist(92),
      ],
    ),
  );
}

class _Artist extends StatelessWidget {
  final double size;

  const _Artist(this.size);

  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      Bone(width: size, height: size, radius: size),
      Bone(width: size * 0.7, height: 12),
    ],
  );
}

/// The logo needs no loading.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      const Logo(size: 30),
      Text('TuneIQ', style: display(20)),
      const Spacer(),
      const Flexible(flex: 4, child: Bone(width: 142, height: 48, radius: 24)),
    ],
  );
}

class _Sleeves extends StatelessWidget {
  final bool next;

  const _Sleeves({this.next = true});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = MediaQuery.sizeOf(context).width;
      final size = next
          ? (width * 0.62).clamp(0.0, 320.0)
          : box.maxWidth / (1 + RecordCover.reach);
      return SizedBox(
        height: size + (next ? 12 : 0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            Bone(width: size, height: size, radius: 6),
            if (next)
              Positioned(
                left: width * 0.74,
                child: Bone(width: size * 0.86, height: size * 0.86, radius: 6),
              ),
          ],
        ),
      );
    },
  );
}

/// The artists to pick from, three in a row.
class ArtistGridSkeleton extends StatelessWidget {
  const ArtistGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: GridView.count(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      childAspectRatio: 0.78,
      crossAxisSpacing: 18,
      mainAxisSpacing: 14,
      children: [
        for (var i = 0; i < 12; i++)
          LayoutBuilder(builder: (_, box) => _Artist(box.maxWidth)),
      ],
    ),
  );
}

/// Covers with a name under each, as in the grid to come.
class PodcastGridSkeleton extends StatelessWidget {
  const PodcastGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: GridView.builder(
      shrinkWrap: true,
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: PodcastTile.grid(context),
      itemCount: 6,
      itemBuilder: (_, _) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1, child: Bone(radius: 12)),
          SizedBox(height: 12),
          Bone(width: 120, height: 14),
          SizedBox(height: 8),
          Bone(width: 80, height: 12),
        ],
      ),
    ),
  );
}
