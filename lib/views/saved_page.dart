import 'package:flutter/material.dart';

import '../api.dart' as api;
import '../constants.dart';
import '../library.dart';
import '../theme.dart';
import '../widgets/message.dart';
import '../widgets/song_tile.dart';
import 'collection_page.dart';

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
          if (songs.isEmpty) {
            return const Message(
              icon: 'bookmark-fav',
              title: 'No saved songs yet',
              text: 'Tap the heart on a song and it stays here.',
            );
          }
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Saved', style: display(30)),
                      const SizedBox(height: 18),
                      Row(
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
                                    builder: (_) => CollectionPage(
                                      title: 'Mix from your saved songs',
                                      load: () => api.mix(songs: seeds),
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
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) => SongTile(songs, i),
              ),
            ],
          );
        },
      ),
    ),
  );
}
