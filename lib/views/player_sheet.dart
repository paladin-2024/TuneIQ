import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart' as api;
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/artwork.dart';
import '../widgets/episode_tile.dart';
import '../widgets/mini_player.dart';
import '../widgets/record_cover.dart';
import '../widgets/song_tile.dart';
import 'artist_page.dart';
import 'collection_page.dart';
import 'podcast_page.dart';

/// The full player. Closes with the page to open next, if the user chose one.
class PlayerSheet extends StatelessWidget {
  const PlayerSheet({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final song = player.song!;
      final episode = song is Episode;
      final colors = Theme.of(context).colorScheme;
      Widget skip(String label, List<List<dynamic>> icon, VoidCallback? go) =>
          IconButton(
            tooltip: label,
            onPressed: go,
            style: IconButton.styleFrom(fixedSize: const Size.square(56)),
            icon: HugeIcon(
              icon: icon,
              color: colors.onSurface.withValues(alpha: go == null ? 0.35 : 1),
              size: 30,
            ),
          );
      Widget jump(int seconds) => skip(
        '${seconds.abs()} seconds ${seconds < 0 ? 'back' : 'forward'}',
        seconds < 0
            ? HugeIcons.strokeRoundedGoBackward15Sec
            : HugeIcons.strokeRoundedGoForward30Sec,
        player.loading || player.failed
            ? null
            : () => player.jump(Duration(seconds: seconds)),
      );
      return Stack(
        children: [
          Positioned.fill(child: Backdrop(song.cover, end: 0.9)),
          SafeArea(
            minimum: EdgeInsets.only(
              top: MediaQueryData.fromView(View.of(context)).padding.top,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Transform.translate(
                      offset: const Offset(-12, 0),
                      child: IconButton(
                        tooltip: 'Close the player',
                        onPressed: () => Navigator.pop(context),
                        icon: HugeIcon(
                          icon: HugeIcons.strokeRoundedArrowDown01,
                          color: colors.onSurface,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final width = box.maxWidth / (1 + RecordCover.reach);
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: episode
                              ? Artwork(
                                  song.cover,
                                  size: box.biggest.shortestSide,
                                  radius: 16,
                                )
                              : RecordCover(
                                  song.cover,
                                  size: width.clamp(0, box.maxHeight),
                                  playing: player.playing,
                                ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: display(28),
                            ),
                            InkWell(
                              onTap: () => Navigator.pop(
                                context,
                                episode
                                    ? PodcastPage(song.artistId)
                                    : ArtistPage(song.artistId),
                              ),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                  minWidth: 48,
                                ),
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!episode) ...[
                        DislikeButton(song, size: 28),
                        SaveButton(song, size: 28),
                      ],
                    ],
                  ),
                  if (song.match != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Reason(song),
                    ),
                  _Seek(enabled: !player.loading && !player.failed),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 24,
                    children: [
                      episode
                          ? jump(-15)
                          : skip(
                              'Previous song',
                              filled(HugeIcons.strokeRoundedPrevious),
                              player.hasPrevious ? player.previous : null,
                            ),
                      const PlayButton(size: 76, background: gold),
                      episode
                          ? jump(30)
                          : skip(
                              'Next song',
                              filled(HugeIcons.strokeRoundedNext),
                              player.hasNext ? player.skip : null,
                            ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    spacing: 12,
                    children: episode
                        ? [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: player.changeSpeed,
                                child: Text('Speed ${_speed(player.speed)}×'),
                              ),
                            ),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(
                                  context,
                                  PodcastPage(song.artistId),
                                ),
                                child: const Text('All episodes'),
                              ),
                            ),
                          ]
                        : [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(
                                  context,
                                  CollectionPage(
                                    title: 'Like ${song.title}',
                                    load: () => api.mix(songs: [song.id]),
                                  ),
                                ),
                                child: const Text('More like this'),
                              ),
                            ),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => launchUrl(
                                  Uri.https(
                                    'open.spotify.com',
                                    '/search/${song.title} ${song.artist}',
                                  ),
                                  mode: LaunchMode.externalApplication,
                                ),
                                child: const Text('Full song'),
                              ),
                            ),
                          ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// "1" and "1.2".
String _speed(double speed) => '$speed'.replaceFirst('.0', '');

class _Seek extends StatelessWidget {
  final bool enabled;

  const _Seek({required this.enabled});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return StreamBuilder(
      stream: player.position,
      builder: (context, snapshot) {
        final total = player.duration.inMilliseconds;
        final at = enabled ? snapshot.data?.inMilliseconds ?? 0 : 0;
        return Column(
          children: [
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                activeTrackColor: onSurface,
                thumbColor: onSurface,
                inactiveTrackColor: onSurface.withValues(alpha: 0.25),
              ),
              child: SizedBox(
                height: 48,
                child: Slider(
                  value: at.clamp(0, total).toDouble(),
                  max: total.toDouble(),
                  label: 'Position',
                  semanticFormatterCallback: (ms) => _time(ms.round()),
                  onChanged: enabled
                      ? (ms) => player.seek(Duration(milliseconds: ms.round()))
                      : null,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_time(at), style: _figures),
                Text(
                  player.failed
                      ? 'Couldn’t play this one'
                      : player.song is Episode
                      ? '${spokenLength(Duration(milliseconds: total - at.clamp(0, total)))} left'
                      : 'Preview from Deezer',
                  style: _figures,
                ),
                Text(_time(total), style: _figures),
              ],
            ),
          ],
        );
      },
    );
  }

  static const _figures = TextStyle(
    fontSize: 13,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static String _time(int ms) {
    final time = Duration(seconds: (ms / 1000).round());
    String two(int number) => '${number % 60}'.padLeft(2, '0');
    return time.inHours == 0
        ? '${time.inMinutes}:${two(time.inSeconds)}'
        : '${time.inHours}:${two(time.inMinutes)}:${two(time.inSeconds)}';
  }
}
