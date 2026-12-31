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

/// Plays the 30-second previews of a list of songs one after the other.
class Player extends ChangeNotifier {
  Player([this._create = AudioPlayer.new, this._download = _keep]);

  final AudioPlayer Function() _create;
  final Future<String> Function(int id, String link) _download;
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
  Duration get at => _audio.position;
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

  Future<void> seek(Duration position) async {
    await _audio.seek(position);
    notifyListeners();
  }

  final _ready = <int, _Ready>{};

  /// Gets a clip before it is needed, so it starts at once.
  void prepare(Song song) {
    if (!song.playable) return;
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
      await _open(song!, request);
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
