import 'package:flutter/material.dart';

import '../constants.dart';
import '../library.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/message.dart';
import '../widgets/mix_row.dart';
import '../widgets/song_tile.dart';
import 'collection_page.dart';
import 'pick_page.dart';

class SavedPage extends StatelessWidget {
  const SavedPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: library,
        builder: (context, _) {
          final songs = library.songs;
          if (songs.isEmpty && library.mixes.isEmpty) {
            return Message(
              icon: 'bookmark-fav',
              title: 'Nothing saved yet',
              text: 'Songs you tap the heart on and mixes you make stay here.',
              action: 'Make a mix',
              onAction: () => makeMix(context),
            );
          }
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Text('Saved', style: display(30)),
                ),
              ),
              const SliverToBoxAdapter(child: MixRow()),
              if (songs.isNotEmpty) ...[
                if (library.mixes.isNotEmpty)
                  const SliverToBoxAdapter(child: SectionTitle('Your songs')),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      library.mixes.isEmpty ? 18 : 0,
                      20,
                      16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              final seeds = songs
                                  .take(maxPicks)
                                  .map((s) => s.id);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CollectionPage.mix(
                                    'Mix from your saved songs',
                                    songs: seeds,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Make a mix from these'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        PlayAllButton(songs),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: songs.length,
                  itemBuilder: (_, i) => SongTile(songs, i),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    ),
  );
}
