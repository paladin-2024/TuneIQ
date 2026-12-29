import 'package:flutter/material.dart';

import '../models.dart';
import '../views/podcast_page.dart';
import 'artwork.dart';

/// A podcast's cover with its name, which opens its page.
class PodcastTile extends StatelessWidget {
  final Podcast podcast;

  const PodcastTile(this.podcast, {super.key});

  /// Two in a row on a phone. The names need more room when the user has set a
  /// larger text size.
  static SliverGridDelegate grid(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width - 40;
    final columns = (width / 200).ceil();
    final cover = (width - 16 * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: 16,
      mainAxisSpacing: 20,
      mainAxisExtent: cover + 14 + MediaQuery.textScalerOf(context).scale(62),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PodcastPage(podcast.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Artwork(podcast.cover, radius: 12),
          ),
          const SizedBox(height: 10),
          Text(
            podcast.title,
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
            podcast.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.25,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
