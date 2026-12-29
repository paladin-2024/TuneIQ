import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../views/player_sheet.dart';
import 'artwork.dart';

class MiniPlayer extends StatelessWidget {
  /// Opens a page the user chose in the full player.
  final void Function(Widget page) onOpen;

  const MiniPlayer({super.key, required this.onOpen});

  Future<void> _expand(BuildContext context) async {
    final page = await showModalBottomSheet<Widget>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(),
      builder: (_) => const PlayerSheet(),
    );
    if (page != null) onOpen(page);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final song = player.song;
      if (song == null) return const SizedBox();
      final colors = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Material(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _expand(context),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 6),
                  child: Row(
                    children: [
                      Artwork(song.cover, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              player.failed
                                  ? 'Couldn’t play this one'
                                  : song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PlayButton(size: 48),
                      if (song is Episode)
                        IconButton(
                          tooltip: '30 seconds forward',
                          onPressed: () =>
                              player.jump(const Duration(seconds: 30)),
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedGoForward30Sec,
                            color: colors.onSurface,
                          ),
                        )
                      else
                        IconButton(
                          tooltip: 'Next song',
                          onPressed: player.hasNext ? player.skip : null,
                          icon: HugeIcon(
                            icon: filled(HugeIcons.strokeRoundedNext),
                            color: player.hasNext
                                ? colors.onSurface
                                : colors.outlineVariant,
                            size: 22,
                          ),
                        ),
                    ],
                  ),
                ),
                _Progress(loading: player.loading),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Progress extends StatelessWidget {
  final bool loading;

  const _Progress({required this.loading});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: player.position,
    builder: (context, snapshot) {
      final position = snapshot.data ?? Duration.zero;
      return ExcludeSemantics(
        child: LinearProgressIndicator(
          minHeight: 3,
          color: gold,
          backgroundColor: Colors.transparent,
          value: loading
              ? null
              : (position.inMilliseconds / player.duration.inMilliseconds)
                    .clamp(0, 1),
        ),
      );
    },
  );
}

class PlayButton extends StatelessWidget {
  final double size;
  final Color? background;

  const PlayButton({super.key, required this.size, this.background});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) => IconButton(
      tooltip: player.playing ? 'Pause' : 'Play',
      onPressed: player.toggle,
      style: IconButton.styleFrom(
        backgroundColor: background,
        fixedSize: Size.square(size),
      ),
      icon: HugeIcon(
        icon: player.playing ? pauseIcon : playIcon,
        color: background == null
            ? Theme.of(context).colorScheme.onSurface
            : const Color(0xFF1C1D20),
        size: size / 2.2,
      ),
    ),
  );
}
