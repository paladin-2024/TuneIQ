import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import 'artwork.dart';

/// Tapping plays [songs] from this one on.
class SongTile extends StatelessWidget {
  final List<Song> songs;
  final int index;

  const SongTile(this.songs, this.index, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final song = songs[index];
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final current = player.song?.id == song.id;
        return ListTile(
          contentPadding: const EdgeInsets.only(left: 20, right: 8),
          enabled: song.playable,
          selected: current,
          selectedColor: colors.tertiary,
          onTap: () => current ? player.toggle() : player.play(songs, song),
          leading: Stack(
            alignment: Alignment.center,
            children: [
              Artwork(song.cover, size: 52),
              if (current)
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: HugeIcon(
                      icon: player.playing ? pauseIcon : playIcon,
                      color: gold,
                      size: 22,
                    ),
                  ),
                ),
            ],
          ),
          title: Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            !song.playable
                ? '${song.artist}, no preview'
                : library.showsMatch && song.match != null
                ? '${song.match}% match, ${song.artist}'
                : song.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
          ),
          trailing: SaveButton(song),
        );
      },
    );
  }
}

/// How sure the app is and why, in words it can stand by.
class Reason extends StatelessWidget {
  final Song song;

  const Reason(this.song, {super.key});

  @override
  Widget build(BuildContext context) {
    final because = song.because.isEmpty
        ? 'A guess outside what you know'
        : 'Because you love ${song.because.join(' and ')}';
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        library.showsMatch ? '${song.match}% match. $because' : because,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 15, height: 1.35),
      ),
    );
  }
}

/// Teaches the app without saving anything, and goes on to the next song.
class DislikeButton extends StatelessWidget {
  final Song song;
  final double size;

  const DislikeButton(this.song, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final disliked = library.opinion(song) == Vote.no;
      const thumb = HugeIcons.strokeRoundedThumbsDown;
      return IconButton(
        tooltip: disliked ? 'Take back “not for me”' : 'Not for me',
        onPressed: () {
          if (library.isSaved(song)) library.toggle(song);
          library.vote(song, disliked ? null : Vote.no);
          if (!disliked && player.song?.id == song.id) player.next();
        },
        icon: HugeIcon(
          icon: disliked ? filled(thumb) : thumb,
          color: disliked ? colors.onSurface : colors.onSurfaceVariant,
          size: size,
        ),
      );
    },
  );
}

class SaveButton extends StatelessWidget {
  final Song song;
  final double size;

  const SaveButton(this.song, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final saved = library.isSaved(song);
      const heart = HugeIcons.strokeRoundedFavourite;
      return IconButton(
        tooltip: saved ? 'Remove ${song.title}' : 'Save ${song.title}',
        onPressed: () => library.toggle(song),
        icon: HugeIcon(
          icon: saved ? filled(heart) : heart,
          color: saved ? colors.tertiary : colors.onSurfaceVariant,
          size: size,
        ),
      );
    },
  );
}
