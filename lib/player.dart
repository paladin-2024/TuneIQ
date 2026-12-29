import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'api.dart';
import 'library.dart';
import 'models.dart';

var player = Player();

/// Plays the 30-second previews of a list of songs one after the other.
class Player extends ChangeNotifier {
  Player([this._create = AudioPlayer.new]);

  final AudioPlayer Function() _create;
  late final AudioPlayer _audio = _create()
    ..playerStateStream.listen(_onStateChanged);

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
  Duration get duration => _audio.duration ?? const Duration(seconds: 30);

  Future<void> play(List<Song> songs, [Song? first]) {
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
    if (playing && _audio.position < const Duration(seconds: 10)) {
      library.vote(song!, Vote.skip);
    }
    await next();
  }

  /// Ends the queue, so nothing shows as playing.
  void stop() {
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
      final url = await previewUrl(song!.id);
      if (request != _request) return;
      await _audio.setUrl(url);
      if (request != _request) return;
      _resume();
    } on Exception {
      if (request != _request) return;
      failed = true;
    }
    loading = false;
    notifyListeners();
  }

  /// just_audio's `play` only completes when the song stops.
  void _resume() => _audio.play().ignore();

  void _onStateChanged(PlayerState state) {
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
