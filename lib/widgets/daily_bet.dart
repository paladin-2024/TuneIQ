import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import 'artwork.dart';

/// The one song a day the app is surest of. The user decides who won.
class DailyBet extends StatelessWidget {
  const DailyBet({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, player]),
    builder: (context, _) {
      final song = library.bet;
      if (song == null) return const SizedBox();
      final colors = Theme.of(context).colorScheme;
      final opinion = library.opinion(song);
      final judged = opinion != null && opinion.abs() == 1;
      final streak = library.betStreak;
      final current = player.song?.id == song.id;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 36, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Today’s bet', style: display(20)),
                  ),
                ),
                if (streak > 1)
                  Text(
                    '$streak in a row',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.tertiary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Material(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () =>
                          current ? player.toggle() : player.play([song]),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Artwork(song.cover, size: 88),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 4,
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: display(18),
                                  ),
                                  Text(
                                    song.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            HugeIcon(
                              icon: current && player.playing
                                  ? pauseIcon
                                  : playIcon,
                              color: colors.onSurface,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: judged
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              opinion > 0
                                  ? 'It was right. A new bet tomorrow.'
                                  : 'You won. It learned from that, and bets '
                                        'again tomorrow.',
                              style: const TextStyle(fontSize: 15, height: 1.4),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 14,
                            children: [
                              Text(
                                library.showsMatch
                                    ? 'The app is ${song.match}% sure you’ll '
                                          'love it. Was it right?'
                                    : 'The app thinks you’ll love it. Was it '
                                          'right?',
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.4,
                                ),
                              ),
                              Row(
                                spacing: 12,
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          library.vote(song, Vote.no),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: colors.onSurface,
                                      ),
                                      child: const Text('Wrong'),
                                    ),
                                  ),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () =>
                                          library.vote(song, Vote.love),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: gold,
                                        foregroundColor: const Color(
                                          0xFF1C1D20,
                                        ),
                                      ),
                                      child: const Text('Right'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
