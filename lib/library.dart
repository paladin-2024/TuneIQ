import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

var library = Library();

/// What the user picked and saved, kept on the device.
class Library extends ChangeNotifier {
  /// Whether the user has been through the welcome pages.
  bool onboarded = false;

  /// The most votes the backend takes; the oldest go first.
  static const _maxVotes = 400;

  /// Genre ids from the taste test.
  List<String> genres = [];

  /// 0 for familiar to 1 for surprising.
  double adventure = 0.3;

  List<Vote> _votes = [];
  List<Artist> _artists = [];
  List<Song> _pickedSongs = [];
  List<Song> _songs = [];

  /// Loved without judging a clip, like [pickedSongs].
  List<Artist> get artists => _artists;
  List<Song> get pickedSongs => _pickedSongs;

  /// Saved songs, newest first.
  List<Song> get songs => _songs;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    List read(String key) => jsonDecode(prefs.getString(key) ?? '[]');
    onboarded = prefs.getBool('onboarded') ?? false;
    genres = prefs.getStringList('genres') ?? [];
    adventure = prefs.getDouble('adventure') ?? adventure;
    _votes = [for (final v in read('votes')) Vote.fromJson(v)];
    _madeFrom = prefs.getString('playlists_from') ?? '';
    _bets = [
      for (final bet in read('bets'))
        (day: bet['day'], song: Song.fromJson(bet['song'])),
    ];
    playlists = switch (prefs.getString('playlists')) {
      final kept? => {
        for (final MapEntry(:key, :value) in (jsonDecode(kept) as Map).entries)
          key: [for (final s in value) Song.fromJson(s)],
      },
      null => null,
    };
    _artists = [for (final a in read('artists')) Artist.fromJson(a)];
    _pickedSongs = [for (final s in read('picked_songs')) Song.fromJson(s)];
    _songs = [for (final s in read('songs')) Song.fromJson(s)];
    _mixes = [for (final mix in read('mixes')) _mix(mix)];
    _daily = [for (final mix in read('daily')) _mix(mix)];
    _dailyDay = prefs.getString('daily_day') ?? '';
    _playlistsDay = prefs.getString('playlists_day') ?? '';
    _suggested = [
      for (final s in read('suggested'))
        (day: s['day'], ids: {...(s['ids'] as List).cast<int>()}),
    ];
    _podcasts = [for (final p in read('podcasts')) Podcast.fromJson(p)];
    _started = [
      for (final s in read('started'))
        (
          episode: Episode.fromJson(s['episode']),
          at: Duration(seconds: s['at']),
        ),
    ];
  }

  static Mix _mix(Map json) => (
    title: json['title'],
    songs: [for (final s in json['songs']) Song.fromJson(s)],
    // Mixes from before they counted have none.
    seeds: [for (final v in json['seeds'] ?? []) Vote.fromJson(v)],
  );

  static Map _mixJson(Mix mix) => {
    'title': mix.title,
    'songs': mix.songs,
    'seeds': mix.seeds,
  };

  /// Such as 2026-12-29.
  static String get _today => '${DateTime.now()}'.substring(0, 10);

  /// Oldest first. A new vote on a song replaces the one before.
  List<Vote> get votes => _votes;

  /// Everything the playlists are made from.
  ///
  /// The backend starts from the last few loves. So the newest mix comes last,
  /// with two of its artists or songs: the rest is for what the user judged.
  List<Vote> get taste {
    final mixed = [for (final mix in _mixes) ...mix.seeds];
    return [
      ...mixed.skip(2).take(60),
      for (final a in _artists)
        Vote(artistId: a.id, artist: a.name, value: Vote.love),
      for (final s in _pickedSongs) Vote.song(s, Vote.love),
      ..._votes,
      ...mixed.take(2),
    ];
  }

  /// The last playlists, so the app opens with them.
  Playlists? playlists;
  String _madeFrom = '';
  String _playlistsDay = '';

  /// Whether the playlists are from another day.
  bool get stale => _playlistsDay != _today;

  /// Whether the user has judged something since they were made.
  bool get outdated => playlists != null && _madeFrom != _tasteKey;

  String get _tasteKey => jsonEncode([
    for (final v in taste) '${v.songId}/${v.artistId}/${v.value}',
  ]);

  /// One song a day, newest last; how the user judged them is in [votes].
  List<({String day, Song song})> _bets = [];

  Song? get bet => _bets.lastOrNull?.song;

  /// Such as 2026-12-29.
  String? get betDay => _bets.lastOrNull?.day;

  /// How many bets in a row the app won, not counting an open one.
  int get betStreak => _bets.reversed
      .map((bet) => opinion(bet.song))
      .skipWhile((opinion) => opinion == null || opinion.abs() != 1)
      .takeWhile((opinion) => opinion == Vote.love)
      .length;

  /// Bets on the best match the user has not judged, once a day.
  void placeBet() {
    final day = _today;
    if (_bets.lastOrNull?.day == day) return;
    final open = [
      for (final song in playlists?.values.expand((songs) => songs) ?? <Song>[])
        if (opinion(song) == null && !_bets.any((b) => b.song.id == song.id))
          song,
    ]..sort((a, b) => (b.match ?? 0).compareTo(a.match ?? 0));
    if (open.isEmpty) return;
    _bets = [
      ..._bets.skip(_bets.length > 60 ? 1 : 0),
      (day: day, song: open.first),
    ];
    _save('bets', [
      for (final bet in _bets) {'day': bet.day, 'song': bet.song},
    ]);
  }

  Future<void> keepPlaylists(Playlists fresh) async {
    playlists = fresh;
    _madeFrom = _tasteKey;
    _playlistsDay = _today;
    _suggest(fresh.values.expand((songs) => songs));
    placeBet();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('playlists', jsonEncode(fresh));
    await prefs.setString('playlists_from', _madeFrom);
    await prefs.setString('playlists_day', _playlistsDay);
  }

  List<Mix> _daily = [];
  String _dailyDay = '';

  /// Today's mixes; null until they are made.
  List<Mix>? get daily => _dailyDay == _today ? _daily : null;

  Future<void> keepDaily(List<Mix> made) async {
    _daily = [];
    for (final mix in made) {
      _daily = [
        ..._daily,
        (title: freeTitle(mix.title), songs: mix.songs, seeds: mix.seeds),
      ];
    }
    _dailyDay = _today;
    _suggest(made.expand((mix) => mix.songs));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('daily_day', _dailyDay);
    await _save('daily', [for (final mix in _daily) _mixJson(mix)]);
  }

  /// The songs of the playlists and daily mixes, by day, newest last.
  List<({String day, Set<int> ids})> _suggested = [];

  /// What was suggested on the last days before today, at most as many as the
  /// backend takes.
  List<int> get recentSongs => {
    for (final s in _suggested.reversed)
      if (s.day != _today) ...s.ids,
  }.take(1000).toList();

  void _suggest(Iterable<Song> songs) {
    final today = _today;
    final before = [..._suggested.where((s) => s.day != today)];
    _suggested = [
      ...before.skip(before.length > 4 ? before.length - 4 : 0),
      (
        day: today,
        ids: {
          for (final s in _suggested)
            if (s.day == today) ...s.ids,
          for (final song in songs) song.id,
        },
      ),
    ];
    _save('suggested', [
      for (final s in _suggested)
        {
          'day': s.day,
          'ids': [...s.ids],
        },
    ]);
  }

  bool get hasTaste => taste.any((vote) => vote.value > 0);

  double? opinion(Song song) =>
      _votes.where((v) => v.songId == song.id).firstOrNull?.value;

  /// How many predictions [score] looks back on.
  static const recent = 20;

  /// For the last songs the app predicted and the user then judged, whether it
  /// was right; newest last. A skip is no judgement.
  List<bool> get results {
    final judged = [
      for (final v in _votes)
        if (v.match != null && v.value.abs() == 1)
          (v.match! >= 50) == (v.value > 0),
    ];
    return judged.sublist(judged.length > recent ? judged.length - recent : 0);
  }

  ({int right, int total}) get score =>
      (right: results.where((right) => right).length, total: results.length);

  Set<String> get lovedArtists => {
    for (final vote in taste)
      if (vote.value > 0) vote.artist,
  };

  /// Below this the app knows too little to put a number on a song.
  static const enoughVotes = 8;

  bool get showsMatch =>
      taste.where((vote) => vote.value.abs() == 1).length >= enoughVotes;

  /// Saves the vote; null takes it back. A skip never replaces a judgement.
  void vote(Song song, double? value) {
    final before = opinion(song);
    if (value == Vote.skip && before != null) return;
    _votes = [
      ..._votes.where((v) => v.songId != song.id),
      if (value != null) Vote.song(song, value),
    ];
    if (_votes.length > _maxVotes) {
      _votes = _votes.sublist(_votes.length - _maxVotes);
    }
    _save('votes', _votes);
  }

  Future<void> setAdventure(double value) async {
    adventure = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('adventure', value);
  }

  /// Ends the taste test: [answers] go on top of what the user thought before.
  Future<void> finishTaste(List<String> genres, List<Vote> answers) async {
    this.genres = genres;
    final ids = {for (final vote in answers) vote.songId};
    _votes = [..._votes.where((v) => !ids.contains(v.songId)), ...answers];
    await _save('votes', _votes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('genres', genres);
  }

  Future<void> finishOnboarding() async {
    onboarded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
  }

  void pick(List<Artist> artists, [List<Song> songs = const []]) {
    _artists = artists;
    _pickedSongs = songs;
    _save('artists', artists);
    _save('picked_songs', songs);
  }

  List<Podcast> _podcasts = [];

  /// The podcasts the user follows, newest first.
  List<Podcast> get podcasts => _podcasts;

  bool follows(Podcast podcast) => _podcasts.any((p) => p.id == podcast.id);

  void follow(Podcast podcast) {
    _podcasts = follows(podcast)
        ? [..._podcasts.where((p) => p.id != podcast.id)]
        : [podcast, ..._podcasts];
    _save('podcasts', _podcasts);
  }

  List<({Episode episode, Duration at})> _started = [];

  /// Episodes the user has not finished and where they stopped, last heard
  /// first.
  List<({Episode episode, Duration at})> get started => _started;

  Duration? placeIn(Song episode) =>
      _started.where((s) => s.episode.id == episode.id).firstOrNull?.at;

  /// Forgets an episode that has barely begun or is as good as over.
  void keepPlace(Episode episode, Duration at, Duration length) {
    final open =
        at >= const Duration(seconds: 10) &&
        at < length - const Duration(seconds: 20);
    if (!open && placeIn(episode) == null) return;
    _started = [
      if (open) (episode: episode, at: at),
      ..._started.where((s) => s.episode.id != episode.id).take(19),
    ];
    _save('started', [
      for (final s in _started) {'episode': s.episode, 'at': s.at.inSeconds},
    ]);
  }

  List<Mix> _mixes = [];

  /// Newest first; the oldest goes when there are more than 30.
  List<Mix> get mixes => _mixes;

  /// Replaces the mix with the same title.
  void keepMix(Mix mix) =>
      _setMixes([mix, ..._mixes.where((m) => m.title != mix.title).take(29)]);

  /// [title], or with a number behind it when another mix has it, also one of
  /// today's.
  String freeTitle(String title) {
    var free = title;
    for (var i = 2; [..._mixes, ..._daily].any((m) => m.title == free); i++) {
      free = '$title $i';
    }
    return free;
  }

  void renameMix(String from, String to) => _setMixes([
    for (final m in _mixes)
      m.title == from ? (title: to, songs: m.songs, seeds: m.seeds) : m,
  ]);

  void dropMix(String title) =>
      _setMixes([..._mixes.where((m) => m.title != title)]);

  void _setMixes(List<Mix> mixes) {
    _mixes = mixes;
    _save('mixes', [for (final mix in mixes) _mixJson(mix)]);
  }

  bool isSaved(Song song) => _songs.any((s) => s.id == song.id);

  /// Saving a song is also loving it.
  void toggle(Song song) {
    final saved = isSaved(song);
    _songs = saved
        ? [..._songs.where((s) => s.id != song.id)]
        : [song, ..._songs];
    _save('songs', _songs);
    vote(song, saved ? null : Vote.love);
  }

  Future<void> _save(String key, List value) async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(value));
  }
}
