import 'dart:convert';
import 'dart:ui';

import 'package:http/http.dart';

import 'constants.dart';
import 'models.dart';

Future<Listing> search(String query) async =>
    _listing(await _get('/search', {'query': query}));

Future<Listing> genre(String id) async => _listing(await _get('/genres/$id'));

/// Up to [maxPicks] artists and songs together.
Future<Listing> mix({
  Iterable<int> artists = const [],
  Iterable<int> songs = const [],
}) async => _listing(
  await _get('/mix', {
    if (artists.isNotEmpty) 'artists': artists.join(','),
    if (songs.isNotEmpty) 'songs': songs.join(','),
  }),
);

/// The next song of the taste test; null when there is nothing left to ask.
Future<Song?> nextQuestion(List<String> genres, List<Vote> votes) async {
  final data = await _send('/taste/next', {'genres': genres, 'votes': votes});
  return data['song'] == null ? null : Song.fromJson(data['song']);
}

/// [adventure] goes from 0, familiar, to 1, surprising.
///
/// Songs in [recent] only come when nothing else is left.
Future<Playlists> playlists(
  List<Vote> votes,
  double adventure,
  List<int> recent,
) async {
  final data = await _send('/playlists', {
    'votes': votes,
    'adventure': adventure,
    'recent': recent,
  });
  return {
    for (final MapEntry(:key, :value) in data.entries)
      key: [for (final pick in value) _picked(pick)],
  };
}

/// A mix for each side of the user's taste, without the songs in [recent].
Future<List<Mix>> dailyMixes(List<Vote> votes, List<int> recent) async {
  final data = await _send('/daily', {'votes': votes, 'recent': recent});
  return [
    for (final mix in data['mixes'])
      (
        title: switch (mix['artists'] as List) {
          [final only] => 'Around $only',
          final artists => '${artists[0]} and ${artists[1]}',
        },
        songs: [for (final pick in mix['songs']) _picked(pick)],
        seeds: <Vote>[],
      ),
  ];
}

Future<Sky> map(List<Vote> votes) async {
  final data = await _send('/map', {'votes': votes});
  return (
    stars: [for (final star in data['stars']) Star.fromJson(star)],
    you: data['you'] == null ? null : Star.fromJson(data['you']),
  );
}

/// Songs for two people.
Future<Listing> blend(List<Vote> mine, List<Vote> theirs) async {
  final data = await _send('/blend', {
    'mine': {'votes': mine},
    'theirs': {'votes': theirs},
  });
  return (
    artists: <Artist>[],
    songs: [for (final pick in data['songs']) _picked(pick)],
  );
}

Song _picked(Map pick) => Song.fromJson({
  ...pick['song'],
  'match': pick['match'],
  'because': pick['because'],
});

/// The artist, and as a listing their top songs and similar artists.
Future<(Artist, Listing)> artistPage(int id) async {
  final data = await _get('/artists/$id');
  return (
    Artist.fromJson(data['artist']),
    _listing({'artists': data['similar'], 'songs': data['songs']}),
  );
}

/// The most played podcasts where the user lives. [topic] is an id in
/// [podcastTopics].
Future<List<Podcast>> topPodcasts(String topic) async {
  final country = PlatformDispatcher.instance.locale.countryCode ?? '';
  return _podcasts(
    await _get('/podcasts/top/$topic', {
      // Some locales have a number for a whole region.
      if (country.length == 2) 'country': country,
    }),
  );
}

Future<List<Podcast>> searchPodcasts(String query) async =>
    _podcasts(await _get('/podcasts/search', {'query': query}));

List<Podcast> _podcasts(Map data) => [
  for (final p in data['podcasts']) Podcast.fromJson(p),
];

/// The podcast and its newest episodes, newest first.
Future<(Podcast, List<Episode>)> podcast(int id) async {
  final data = await _get('/podcasts/$id');
  return (
    Podcast.fromJson(data['podcast']),
    [for (final e in data['episodes']) Episode.fromJson(e)],
  );
}

/// Links expire after a few minutes: ask again each time.
Future<String> previewUrl(int songId) async =>
    (await _get('/songs/$songId/preview'))['url'];

Listing _listing(Map data) => (
  artists: [for (final a in data['artists'] ?? []) Artist.fromJson(a)],
  songs: [for (final s in data['songs']) Song.fromJson(s)],
);

Future<Map> _get(String path, [Map<String, String>? query]) async {
  final uri = Uri.parse('$apiUrl$path').replace(queryParameters: query);
  return _read(uri, get(uri));
}

Future<Map> _send(String path, Object body) {
  final uri = Uri.parse('$apiUrl$path');
  return _read(
    uri,
    post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ),
  );
}

/// The first playlists take many requests to Deezer.
Future<Map> _read(Uri uri, Future<Response> request) async {
  final response = await request.timeout(const Duration(seconds: 40));
  if (response.statusCode != 200) {
    throw ClientException('Backend returned ${response.statusCode}', uri);
  }
  return jsonDecode(utf8.decode(response.bodyBytes));
}
