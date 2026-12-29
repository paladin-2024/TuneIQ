import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'api.dart';
import 'library.dart';
import 'models.dart';

var player = Player();

/// Plays the 30-second previews of a list of songs one after the other, or a
/// whole podcast episode.
class Player extends ChangeNotifier {
  Player([this._create = AudioPlayer.new]);

  final AudioPlayer Function() _create;
  late final AudioPlayer _audio = _create()
    ..playerStateStream.listen(_onStateChanged)
    ..positionStream.listen(_onPosition);

  List<Song> _queue = [];
  int _index = 0;
  int _request = 0;
  bool loading = false;
  bool failed = false;

  Song? get song => _queue.isEmpty ? null : _queue[_index];
  bool get playing => song != null && !loading && _audio.playing;
  bool get hasNext => _index + 1 < _queue.length;
  bool get hasPrevious => _index > 0;
  Stream<Duration> get position => _audio.positionStream;
  Duration get duration =>
      _audio.duration ??
      switch (song) {
        Episode(:final length) => length,
        _ => const Duration(seconds: 30),
      };

  static const speeds = [1.0, 1.2, 1.5, 2.0];

  /// How fast episodes play; songs always play at their own speed.
  double speed = 1;

  void changeSpeed() {
    speed = speeds[(speeds.indexOf(speed) + 1) % speeds.length];
    _audio.setSpeed(speed);
    notifyListeners();
  }

  /// Moves within an episode, back when [by] is negative.
  Future<void> jump(Duration by) {
    final to = _audio.position + by;
    return seek(
      to < Duration.zero
          ? Duration.zero
          : to > duration
          ? duration
          : to,
    );
  }

  Duration _kept = Duration.zero;

  /// So an episode goes on where the user stopped, even if the app is closed.
  void _keepPlace() {
    if (song case final Episode episode when !loading && !failed) {
      _kept = _audio.position;
      library.keepPlace(episode, _kept, duration);
    }
  }

  void _onPosition(Duration at) {
    if ((at - _kept).abs() > const Duration(seconds: 10)) _keepPlace();
  }

  Future<void> play(List<Song> songs, [Song? first]) {
    _keepPlace();
    _queue = [...songs.where((s) => s.playable)];
    if (_queue.isEmpty) return Future.value();
    return _start(first == null ? 0 : _queue.indexOf(first));
  }

  Future<void> toggle() async {
    if (loading) return;
    if (failed) return _start(_index);
    _audio.playing ? await _audio.pause() : _resume();
  }

  /// The user moves on; early, that says something about the song.
  Future<void> skip() async {
    if (song is! Episode &&
        playing &&
        _audio.position < const Duration(seconds: 10)) {
      library.vote(song!, Vote.skip);
    }
    await next();
  }

  /// Ends the queue, so nothing shows as playing.
  void stop() {
    _keepPlace();
    _request++;
    _queue = [];
    loading = false;
    failed = false;
    _audio.pause().ignore();
    notifyListeners();
  }

  Future<void> next() async => hasNext ? _start(_index + 1) : null;

  Future<void> previous() async => hasPrevious ? _start(_index - 1) : null;

  Future<void> seek(Duration position) => _audio.seek(position);

  /// The newest call wins when the user skips faster than songs load.
  Future<void> _start(int index) async {
    final request = ++_request;
    _index = index;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      await _audio.pause();
      if (song case final Episode episode) {
        _kept = library.placeIn(episode) ?? Duration.zero;
        await _audio.setUrl(
          episode.audio,
          initialPosition: _kept,
          tag: _onLockScreen,
        );
        await _audio.setSpeed(speed);
      } else {
        final url = await previewUrl(song!.id);
        if (request != _request) return;
        await _audio.setUrl(url, tag: _onLockScreen);
        await _audio.setSpeed(1);
      }
      if (request != _request) return;
      _resume();
    } on Exception {
      if (request != _request) return;
      failed = true;
    }
    loading = false;
    notifyListeners();
  }

  /// What the lock screen and the notification show.
  MediaItem get _onLockScreen => MediaItem(
    id: '${song!.id}',
    title: song!.title,
    artist: song!.artist,
    artUri: song!.cover.isEmpty ? null : Uri.tryParse(song!.cover),
  );

  /// just_audio's `play` only completes when the song stops.
  void _resume() => _audio.play().ignore();

  void _onStateChanged(PlayerState state) {
    if (!state.playing || state.processingState == ProcessingState.completed) {
      _keepPlace();
    }
    if (state.processingState == ProcessingState.completed &&
        state.playing &&
        !loading) {
      if (hasNext) {
        next();
      } else {
        _audio.pause();
        _audio.seek(Duration.zero);
      }
    }
    notifyListeners();
  }
}
