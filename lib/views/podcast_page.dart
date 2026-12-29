import 'package:flutter/material.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/artwork.dart';
import '../widgets/episode_tile.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';

/// A podcast and its newest episodes.
class PodcastPage extends StatelessWidget {
  final int id;

  const PodcastPage(this.id, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      leading: const RoundBackButton(),
    ),
    body: Loader(
      load: () => api.podcast(id),
      what: 'podcast',
      skeleton: const Skeleton.podcast(),
      builder: (page, _) {
        final (podcast, episodes) = page;
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Header(podcast)),
            if (episodes.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Message(
                  icon: 'mic',
                  title: 'No episodes to play',
                  text: 'This podcast only offers its episodes elsewhere.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 24),
                sliver: SliverList.separated(
                  itemCount: episodes.length,
                  itemBuilder: (_, i) => EpisodeTile(episodes[i]),
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Header extends StatelessWidget {
  final Podcast podcast;

  const _Header(this.podcast);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: Backdrop(podcast.cover)),
      SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 56, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Artwork(podcast.cover, size: 168, radius: 16),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(podcast.title, style: display(28)),
              ),
              const SizedBox(height: 6),
              Text(podcast.author, style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 18),
              ListenableBuilder(
                listenable: library,
                builder: (context, _) {
                  final follows = library.follows(podcast);
                  void change() => library.follow(podcast);
                  return follows
                      ? OutlinedButton(
                          onPressed: change,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.onSurface,
                          ),
                          child: const Text('Following'),
                        )
                      : FilledButton(
                          onPressed: change,
                          child: const Text('Follow'),
                        );
                },
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
