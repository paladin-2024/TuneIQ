import 'package:flutter/material.dart';

import '../api.dart' as api;
import '../constants.dart';
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/artwork.dart';
import '../widgets/episode_tile.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/podcast_tile.dart';
import '../widgets/skeleton.dart';
import 'search_page.dart';

/// What the user is in the middle of, what they follow, and what is popular.
class PodcastsPage extends StatefulWidget {
  const PodcastsPage({super.key});

  @override
  State<PodcastsPage> createState() => _PodcastsPageState();
}

class _PodcastsPageState extends State<PodcastsPage> {
  String _query = '';
  String _topic = podcastTopics.first.id;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Semantics(
              header: true,
              child: Text('Podcasts', style: display(30)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SearchField(
              hint: 'Podcasts or hosts',
              onChanged: (query) => setState(() => _query = query),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: CustomScrollView(
              key: ValueKey(_query.isEmpty),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: _query.isEmpty
                  ? [
                      const SliverToBoxAdapter(child: _Yours()),
                      SliverToBoxAdapter(
                        child: _Topics(
                          _topic,
                          (topic) => setState(() => _topic = topic),
                        ),
                      ),
                      _Grid(
                        key: ValueKey(_topic),
                        load: () => api.topPodcasts(_topic),
                        nothing: 'Nothing here right now',
                      ),
                    ]
                  : [
                      _Grid(
                        key: ValueKey(_query),
                        load: () => api.searchPodcasts(_query),
                        nothing: 'No match for “$_query”',
                      ),
                    ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Yours extends StatelessWidget {
  const _Yours();

  static const _most = 6;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (library.started.isNotEmpty) ...[
          const SectionTitle('Keep listening'),
          _Row([
            for (final (:episode, :at) in library.started.take(_most))
              _Started(episode, at),
          ]),
        ],
        if (library.podcasts.isNotEmpty) ...[
          const SectionTitle('You follow'),
          _Row([
            for (final podcast in library.podcasts)
              SizedBox(width: 128, child: PodcastTile(podcast)),
          ]),
        ],
        if (library.started.isNotEmpty || library.podcasts.isNotEmpty)
          const SectionTitle('Find more'),
      ],
    ),
  );
}

/// Scrolls sideways past the edge of the page.
class _Row extends StatelessWidget {
  final List<Widget> children;

  const _Row(this.children);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: children,
    ),
  );
}

class _Started extends StatelessWidget {
  final Episode episode;
  final Duration at;

  const _Started(this.episode, this.at);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final current = player.song?.id == episode.id;
      return Semantics(
        button: true,
        selected: current,
        child: SizedBox(
          width: 300,
          child: Material(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => current ? player.toggle() : player.play([episode]),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Artwork(episode.cover, size: 76),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            // Always two lines high, so the cards are equal.
                            '${episode.title}\n',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            semanticsLabel: episode.title,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              color: current
                                  ? colors.tertiary
                                  : colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            episodeTime(episode),
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (episode.length > Duration.zero) ...[
                            const SizedBox(height: 6),
                            EpisodeProgress(episode, at),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Topics extends StatelessWidget {
  final String topic;
  final ValueChanged<String> onChanged;

  const _Topics(this.topic, this.onChanged);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Row(
      spacing: 8,
      children: [
        for (final (:id, :label) in podcastTopics)
          ChoiceChip(
            label: Text(label),
            selected: id == topic,
            onSelected: (_) => onChanged(id),
          ),
      ],
    ),
  );
}

class _Grid extends StatelessWidget {
  final Future<List<Podcast>> Function() load;
  final String nothing;

  const _Grid({super.key, required this.load, required this.nothing});

  @override
  Widget build(BuildContext context) => Loader(
    sliver: true,
    load: load,
    what: 'podcasts',
    skeleton: const PodcastGridSkeleton(),
    builder: (podcasts, _) => podcasts.isEmpty
        ? SliverFillRemaining(
            hasScrollBody: false,
            child: Message(
              icon: 'zoom',
              title: nothing,
              text: 'Check the spelling, or try something else.',
            ),
          )
        : SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            sliver: SliverGrid.builder(
              gridDelegate: PodcastTile.grid(context),
              itemCount: podcasts.length,
              itemBuilder: (_, i) => PodcastTile(podcasts[i]),
            ),
          ),
  );
}
