import 'dart:ui';

class Artist {
  final int id;
  final String name;
  final String photo;

  const Artist({required this.id, required this.name, required this.photo});

  Artist.fromJson(Map json)
    : id = json['id'],
      name = json['name'],
      photo = json['photo'];

  Map<String, Object> toJson() => {'id': id, 'name': name, 'photo': photo};
}

class Song {
  final int id;
  final String title;
  final String artist;
  final int artistId;
  final String cover;
  final bool playable;

  /// How sure the app was, 0 to 100, and the loved artists it goes by. Only for
  /// songs it suggested.
  final int? match;
  final List<String> because;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.artistId,
    required this.cover,
    this.playable = true,
    this.match,
    this.because = const [],
  });

  Song.fromJson(Map json)
    : id = json['id'],
      title = json['title'],
      artist = json['artist'],
      artistId = json['artist_id'],
      cover = json['cover'],
      playable = json['playable'],
      match = json['match'],
      because = [...?json['because']];

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'artist_id': artistId,
    'cover': cover,
    'playable': playable,
    'match': ?match,
    if (because.isNotEmpty) 'because': because,
  };
}

class Podcast {
  final int id;
  final String title;
  final String author;
  final String cover;

  const Podcast({
    required this.id,
    required this.title,
    required this.author,
    required this.cover,
  });

  Podcast.fromJson(Map json)
    : id = json['id'],
      title = json['title'],
      author = json['author'],
      cover = json['cover'];

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'cover': cover,
  };
}

/// A whole episode, which the player takes like a song: the podcast is its
/// artist. It never counts as a vote.
class Episode extends Song {
  final String audio;
  final String about;
  final DateTime? date;

  /// Zero when the publisher does not say.
  final Duration length;

  Episode.fromJson(Map json)
    : audio = json['audio'],
      about = json['about'],
      date = DateTime.tryParse(json['date']),
      length = Duration(seconds: json['seconds']),
      super(
        id: json['id'],
        title: json['title'],
        artist: json['podcast'],
        artistId: json['podcast_id'],
        cover: json['cover'],
      );

  @override
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'podcast': artist,
    'podcast_id': artistId,
    'cover': cover,
    'audio': audio,
    'about': about,
    'date': date?.toIso8601String() ?? '',
    'seconds': length.inSeconds,
  };
}

/// What the user thinks of a song, or of an artist when [songId] is 0.
class Vote {
  static const love = 1.0, no = -1.0, skip = -0.3;

  /// Put in a mix: less than loving a song by ear.
  static const mixed = 0.7;

  final int songId;
  final int artistId;
  final String artist;
  final double value;

  /// What the app had predicted for the song, if it had.
  final int? match;

  const Vote({
    this.songId = 0,
    required this.artistId,
    required this.artist,
    required this.value,
    this.match,
  });

  Vote.song(Song song, this.value)
    : songId = song.id,
      artistId = song.artistId,
      artist = song.artist,
      match = song.match;

  Vote.fromJson(Map json)
    : songId = json['song_id'],
      artistId = json['artist_id'],
      artist = json['artist'],
      value = (json['value'] as num).toDouble(),
      match = json['match'];

  Map<String, Object> toJson() => {
    'song_id': songId,
    'artist_id': artistId,
    'artist': artist,
    'value': value,
    'match': ?match,
  };
}

/// An artist on the taste map.
class Star {
  final String artist;
  final Offset place;

  /// The share of listeners who play the artist, 0 to 1.
  final double known;
  final int match;

  Star.fromJson(Map json)
    : artist = json['artist'],
      place = Offset(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      ),
      known = (json['known'] as num).toDouble(),
      match = json['match'];
}

/// [you] is the star in the middle of what the user should love.
typedef Sky = ({List<Star> stars, Star? you});

/// The five playlists, by the backend's names for them.
typedef Playlists = Map<String, List<Song>>;

/// What a search, a genre or a mix is made of.
typedef Listing = ({List<Artist> artists, List<Song> songs});

/// A playlist the user made and the app keeps.
///
/// [seeds] are what it was made from, which also says something about the
/// user's taste.
typedef Mix = ({String title, List<Song> songs, List<Vote> seeds});
