import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../spotify.dart';

/// Adds [songs] to the user's Spotify as a playlist called [name].
class SpotifyButton extends StatefulWidget {
  final String name;
  final List<Song> songs;

  const SpotifyButton({super.key, required this.name, required this.songs});

  @override
  State<SpotifyButton> createState() => _SpotifyButtonState();
}

class _SpotifyButtonState extends State<SpotifyButton> {
  bool _busy = false;

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final songs = widget.songs;
    setState(() => _busy = true);
    SnackBar? result;
    try {
      final playlist = await spotify.addPlaylist(widget.name, songs);
      if (playlist != null) {
        final all = playlist.added == songs.length;
        result = SnackBar(
          persist: false,
          duration: const Duration(seconds: 8),
          content: Text(
            all
                ? 'Added to your Spotify'
                : 'Added ${playlist.added} of ${songs.length} songs to your '
                      'Spotify. It doesn’t have the rest.',
          ),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () =>
                launchUrl(playlist.link, mode: LaunchMode.externalApplication),
          ),
        );
      }
    } on SpotifyException catch (e) {
      result = SnackBar(content: Text(e.message));
    } on Exception {
      result = const SnackBar(
        content: Text('Can’t reach Spotify. Check your connection.'),
      );
    }
    if (result != null) messenger.showSnackBar(result);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return OutlinedButton.icon(
      onPressed: _busy ? null : _add,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      icon: _busy
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : HugeIcon(
              icon: HugeIcons.strokeRoundedSpotify,
              color: color,
              size: 22,
            ),
      label: Text(_busy ? 'Adding to Spotify' : 'Add to Spotify'),
    );
  }
}
