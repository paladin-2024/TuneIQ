import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:just_audio/just_audio.dart';

import 'api.dart';
import 'library.dart';
import 'models.dart';

var player = Player();

final _clips = CacheManager(
  Config(
    'clips',
    maxNrOfCacheObjects: 20,
    stalePeriod: const Duration(days: 1),
  ),
);

Future<String> _keep(int id, String link) async =>
    (await _clips.getSingleFile(link, key: '$id')).path;

/// A clip on its way to the phone.
class _Ready {
  _Ready(int id, Future<String> Function(int id, String link) download)
    : link = previewUrl(id) {
    // Browsers have no files to play from.
    if (!kIsWeb) {
      link
          .then((link) => download(id, link))
          .then((path) => file = path)
          .ignore();
    }
    link.ignore();
  }

  final _since = DateTime.now();
  final Future<String> link;
  String? file;

  /// Links work for 15 minutes.
  bool get old =>
      DateTime.now().difference(_since) > const Duration(minutes: 10);
}

/// Plays the 30-second previews of a list of songs one after the other, or a
/// whole podcast episode.
class Player extends ChangeNotifier {
  Player([this._create = AudioPlayer.new, this._download = _keep]);

  final AudioPlayer Function() _create;
  final Future<String> Function(int id, String link) _download;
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
  Duration get at => _audio.position;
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

  Future<void> seek(Duration position) async {
    await _audio.seek(position);
    notifyListeners();
  }

  final _ready = <int, _Ready>{};

  /// Gets a clip before it is needed, so it starts at once.
  void prepare(Song song) {
    if (song is Episode || !song.playable) return;
    _ready.removeWhere((_, clip) => clip.old);
    _ready.putIfAbsent(song.id, () => _Ready(song.id, _download));
  }

  Future<void> _open(Song song, int request) async {
    final clip = _ready.remove(song.id);
    if (clip != null && !clip.old) {
      if (clip.file case final file?) {
        await _audio.setFilePath(file);
        return;
      }
      try {
        final link = await clip.link;
        if (request == _request) await _audio.setUrl(link);
        return;
      } on Exception {
        // Ask again below.
      }
    }
    final link = await previewUrl(song.id);
    if (request == _request) await _audio.setUrl(link);
  }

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
        await _audio.setUrl(episode.audio, initialPosition: _kept);
        await _audio.setSpeed(speed);
      } else {
        await _open(song!, request);
        if (request != _request) return;
        await _audio.setSpeed(1);
      }
      if (request != _request) return;
      _resume();
      if (hasNext) prepare(_queue[_index + 1]);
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
