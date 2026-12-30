import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'player.dart';

/// The controls in the notification panel, on the lock screen and on
/// headphones. They stay while the app is closed.
class MediaControls extends BaseAudioHandler {
  MediaControls() {
    player.addListener(_update);
  }

  static Future<void> start() => AudioService.init(
    builder: MediaControls.new,
    config: const AudioServiceConfig(
      // Made in `MainActivity.java`.
      androidNotificationChannelId: 'tuneiq.playing',
      androidNotificationChannelName: 'Now playing',
      androidNotificationIcon: 'drawable/logo_notification',
      // Otherwise Android may end a closed app as soon as it is paused.
      androidStopForegroundOnPause: false,
    ),
  );

  bool _asked = false;

  void _update() {
    final song = player.song;
    if (song == null) {
      playbackState.add(PlaybackState());
      return;
    }
    if (!_asked) {
      _asked = true;
      // Without a yes, Android may hide the controls. Only Android answers.
      const MethodChannel(
        'tuneiq/notifications',
      ).invokeMethod<void>('ask').onError<MissingPluginException>((_, _) {});
    }
    final item = MediaItem(
      id: '${song.id}',
      title: song.title,
      artist: song.artist,
      artUri: song.cover.isEmpty ? null : Uri.tryParse(song.cover),
      duration: player.loading ? null : player.duration,
    );
    final shown = mediaItem.value;
    if (shown != item || shown?.duration != item.duration) mediaItem.add(item);
    // Between two songs it counts as playing, so the button does not flicker.
    final on = player.playing || player.loading;
    final controls = [
      if (song is Episode)
        MediaControl.rewind
      else if (player.hasPrevious)
        MediaControl.skipToPrevious,
      on ? MediaControl.pause : MediaControl.play,
      if (song is Episode)
        MediaControl.fastForward
      else if (player.hasNext)
        MediaControl.skipToNext,
    ];
    playbackState.add(
      PlaybackState(
        controls: controls,
        androidCompactActionIndices: [for (final (i, _) in controls.indexed) i],
        systemActions: const {MediaAction.seek},
        processingState: player.loading
            ? AudioProcessingState.loading
            : AudioProcessingState.ready,
        playing: on,
        updatePosition: player.loading ? Duration.zero : player.at,
        speed: song is Episode ? player.speed : 1,
      ),
    );
  }

  @override
  Future<void> play() async => player.playing ? null : await player.toggle();

  @override
  Future<void> pause() async => player.playing ? await player.toggle() : null;

  @override
  Future<void> skipToNext() => player.skip();

  @override
  Future<void> skipToPrevious() => player.previous();

  @override
  Future<void> fastForward() => player.jump(const Duration(seconds: 30));

  @override
  Future<void> rewind() => player.jump(const Duration(seconds: -15));

  @override
  Future<void> seek(Duration position) => player.seek(position);

  /// Also when the user swipes the controls away.
  @override
  Future<void> stop() async => player.stop();
}
