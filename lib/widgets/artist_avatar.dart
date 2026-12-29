import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../models.dart';
import '../theme.dart';
import '../views/artist_page.dart';
import 'artwork.dart';

class ArtistAvatar extends StatelessWidget {
  final Artist artist;
  final double size;
  final bool? selected;
  final VoidCallback onTap;

  const ArtistAvatar(
    this.artist, {
    super.key,
    required this.size,
    required this.onTap,
    this.selected,
  });

  /// Three in a row on a phone. The names need more room when the user has set
  /// a larger text size.
  static SliverGridDelegate grid(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width - 40;
    final columns = (width / 158).ceil();
    final photo = (width - 18 * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: 18,
      mainAxisSpacing: 14,
      mainAxisExtent: photo + 12 + MediaQuery.textScalerOf(context).scale(20),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: size,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Stack(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.all(selected == true ? 5 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: selected == true ? 3 : 0,
                      color: selected == true ? gold : Colors.transparent,
                    ),
                  ),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Artwork(artist.photo, radius: size),
                  ),
                ),
                if (selected == true)
                  const Positioned(right: 0, bottom: 0, child: PickedBadge()),
              ],
            ),
            Text(
              artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    ),
  );
}

class PickedBadge extends StatelessWidget {
  const PickedBadge({super.key});

  @override
  Widget build(BuildContext context) => const CircleAvatar(
    radius: 14,
    backgroundColor: gold,
    child: HugeIcon(
      icon: HugeIcons.strokeRoundedTick02,
      color: Color(0xFF1C1D20),
      size: 18,
      strokeWidth: 2.5,
    ),
  );
}

/// A row that scrolls sideways; each artist opens their page.
class ArtistRow extends StatelessWidget {
  final List<Artist> artists;

  const ArtistRow(this.artists, {super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      spacing: 16,
      children: [
        for (final artist in artists)
          ArtistAvatar(
            artist,
            size: 92,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ArtistPage(artist.id)),
            ),
          ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;

  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 14),
    child: Semantics(header: true, child: Text(text, style: display(20))),
  );
}
