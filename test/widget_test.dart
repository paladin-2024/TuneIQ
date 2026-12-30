import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:music_recommendation_system_frontend/library.dart';
import 'package:music_recommendation_system_frontend/main.dart';
import 'package:music_recommendation_system_frontend/models.dart';
import 'package:music_recommendation_system_frontend/player.dart';
import 'package:music_recommendation_system_frontend/spotify.dart';
import 'package:music_recommendation_system_frontend/views/map_page.dart';
import 'package:music_recommendation_system_frontend/widgets/episode_tile.dart';
import 'package:music_recommendation_system_frontend/widgets/artwork.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

const tems = Artist(id: 1, name: 'Tems', photo: '');
const queen = Artist(id: 2, name: 'Queen', photo: '');

Song song(int id, String title, {bool playable = true}) => Song(
  id: id,
  title: title,
  artist: 'Tems',
  artistId: 1,
  cover: '',
  playable: playable,
);

final songs = [
  song(10, 'Free Mind'),
  song(11, 'Silent', playable: false),
  song(12, 'Me & U'),
];

Map pick(Song song, int match) => {
  'song': song,
  'match': match,
  'because': ['Queen'],
};

Map star(String artist, double x, double y) => {
  'artist': artist,
  'x': x,
  'y': y,
  'known': 0.5,
  'match': 80,
};

Map episode(int id, String title) => {
  'id': id,
  'title': title,
  'podcast': 'The Show',
  'podcast_id': 7,
  'cover': '',
  'audio': 'https://x/$id.mp3',
  'about': 'About it',
  'date': '2026-01-02T10:00:00Z',
  'seconds': 3900,
};

/// Stands in for the backend; [broken] paths answer 502.
MockClient backend({Set<String> broken = const {}, List<Request>? log}) =>
    MockClient((request) async {
      final path = request.url.path;
      log?.add(request);
      if (broken.any(path.startsWith)) return Response('', 502);
      return Response.bytes(
        utf8.encode(
          jsonEncode(switch (path) {
            _ when path.startsWith('/songs/') => {'url': 'https://x$path'},
            _ when path.startsWith('/artists/') => {
              'artist': tems,
              'songs': songs,
              'similar': [queen],
            },
            '/taste/next' => {
              'song': song(
                100 + (jsonDecode(request.body)['votes'] as List).length,
                'Clip',
              ),
            },
            '/playlists' => {
              'your_sound': [for (final s in songs) pick(s, 90)],
              'discover': [pick(song(13, 'Higher'), 70)],
              'throwbacks': [],
            },
            '/daily' => {
              'mixes': [
                {
                  'artists': ['Tems', 'Queen'],
                  'songs': [
                    pick(song(20, 'Dawn'), 90),
                    pick(song(21, 'Noon'), 80),
                  ],
                },
                {
                  'artists': ['Queen'],
                  'songs': [pick(song(22, 'Dusk'), 70)],
                },
              ],
            },
            '/map' => {
              'stars': [star('Tems', 0, 0), star('Queen', 0.3, 0.2)],
              'you': star('Tems', 0, 0),
            },
            '/podcasts/search'
                when request.url.queryParameters['query'] == 'zzz' =>
              {'podcasts': []},
            _
                when path.startsWith('/podcasts/top/') ||
                    path == '/podcasts/search' =>
              {
                'podcasts': [
                  {'id': 7, 'title': 'The Show', 'author': 'Host', 'cover': ''},
                ],
              },
            '/podcasts/7' => {
              'podcast': {
                'id': 7,
                'title': 'The Show',
                'author': 'Host',
                'cover': '',
              },
              'episodes': [episode(1000, 'First one'), episode(1001, 'Second')],
            },
            '/blend' => {
              'songs': [pick(song(14, 'Ours'), 80)],
            },
            '/search' when request.url.queryParameters['query'] == 'zzz' => {
              'artists': [],
              'songs': [],
            },
            _ => {
              'artists': [tems, queen],
              'songs': songs,
            },
          }),
        ),
        200,
      );
    });

void main() {
  late FakeAudio audio;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    library = Library()..onboarded = true;
    audio = FakeAudio();
    player = Player(() => audio);
    spotify = Spotify(clientId: '');
    pictureAt = NetworkImage.new;
  });

  Future<void> run(
    WidgetTester tester,
    Future<void> Function() body, {
    MockClient? client,
  }) => runWithClient(() async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await body();
  }, () => client ?? backend());

  /// A playing record never settles.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Images never load in a test, so the splash waits as long as it ever does.
  Future<void> splash(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
  }

  testWidgets('welcomes a new user once, then lets them pick', (tester) async {
    library.onboarded = false;
    await runWithClient(() async {
      await tester.pumpWidget(const MyApp());
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('TuneIQ'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      await splash(tester);
      await tester.tap(find.text('Get started'));
      await settle(tester);
      expect(find.text('Judge by ear'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Judge by ear'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(find.text('Find my taste'));
      await settle(tester);
      expect(find.text('What do you like?'), findsOneWidget);
    }, () => backend());
    final saved = Library();
    await saved.load();
    expect(saved.onboarded, isTrue);
  });

  testWidgets('the welcome works offline and can be skipped', (tester) async {
    library.onboarded = false;
    await runWithClient(() async {
      await tester.pumpWidget(const MyApp());
      await splash(tester);
      await tester.tap(find.text('Get started'));
      await settle(tester);
      await tester.tap(find.text('Skip'));
      await settle(tester);
      expect(find.text('What do you like?'), findsOneWidget);
    }, () => backend(broken: {'/'}));
  });

  testWidgets('a new user judges clips by ear and gets playlists', (
    tester,
  ) async {
    final log = <Request>[];
    await run(tester, client: backend(log: log), () async {
      expect(find.text('Choose at least one'), findsOneWidget);
      await tester.tap(find.text('Pop'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play the clips'));
      await settle(tester);
      expect(player.song!.id, 100);
      await tester.tap(find.text('Not sure, play another'));
      await settle(tester);
      expect(find.text('Clip 1 of 10'), findsOneWidget);
      await tester.drag(find.text('Clip'), const Offset(-200, 0));
      await settle(tester);
      expect(find.text('Clip 2 of 10'), findsOneWidget);
      await tester.drag(find.text('Clip'), const Offset(40, 0));
      await settle(tester);
      expect(find.text('Clip 2 of 10'), findsOneWidget);
      for (var i = 0; i < 9; i++) {
        await tester.tap(find.text('Love it'));
        await settle(tester);
      }
      expect(find.text('Your sound'), findsOneWidget);
      expect(player.song, isNull);
      // Made for both answers during the last clip, so Home asks nothing.
      final asked = [
        for (final request in log)
          if (request.url.path == '/playlists')
            [for (final v in jsonDecode(request.body)['votes']) v['value']],
      ];
      expect(asked, [
        for (final last in [1, -1])
          [0, -1, for (var i = 0; i < 8; i++) 1, last],
      ]);
    });
    final saved = Library();
    await saved.load();
    expect(saved.genres, ['pop']);
    expect(saved.votes, hasLength(11));
    expect(saved.playlists!['your_sound'], hasLength(3));
    expect(saved.outdated, isFalse);
  });

  testWidgets('a failed clip keeps the answers', (tester) async {
    final broken = <String>{};
    await run(tester, client: backend(broken: broken), () async {
      await tester.tap(find.text('Pop'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play the clips'));
      await settle(tester);
      broken.add('/taste');
      // The next clip was ready before the connection went.
      await tester.tap(find.text('Love it'));
      await settle(tester);
      expect(find.text('Clip'), findsOneWidget);
      await tester.tap(find.text('Love it'));
      await settle(tester);
      expect(find.text('Can’t reach the music'), findsOneWidget);
      broken.clear();
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('Clip 3 of 10'), findsOneWidget);
    });
  });

  testWidgets('judging a song offers new playlists and keeps the score', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      expect(find.text('Update'), findsNothing);
      await tester.tap(find.byTooltip('Save Free Mind'));
      await tester.pumpAndSettle();
      expect(library.score, (right: 1, total: 1));
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(find.text('Update'), findsNothing);
      await tester.tap(find.byTooltip('Play all'));
      await settle(tester);
      await tester.tap(find.text('Free Mind').last);
      await settle(tester);
      expect(find.text('Because you love Queen'), findsOneWidget);
      await tester.tap(find.byTooltip('Not for me'));
      await settle(tester);
      expect(library.score, (right: 0, total: 1));
      expect(library.isSaved(songs.first), isFalse);
      expect(player.song!.title, 'Me & U');
      await tester.tap(find.byTooltip('Close the player'));
      await settle(tester);
      await tester.tap(find.text('Taste'));
      await settle(tester);
      expect(find.text('Still learning'), findsOneWidget);
    });
  });

  testWidgets('an early skip counts a little, and never over a judgement', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.byTooltip('Play all'));
      await settle(tester);
      await tester.tap(find.byTooltip('Next song'));
      await settle(tester);
      expect(library.opinion(songs.first), Vote.skip);
      expect(library.score.total, 0);
      library.vote(songs.first, Vote.love);
      library.vote(songs.first, Vote.skip);
      expect(library.opinion(songs.first), Vote.love);
    });
  });

  testWidgets('the old playlists stay when an update fails', (tester) async {
    final broken = <String>{};
    library.pick([tems]);
    await run(tester, client: backend(broken: broken), () async {
      broken.add('/playlists');
      await tester.tap(find.byTooltip('Save Free Mind'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update'));
      await settle(tester);
      expect(find.textContaining('Couldn’t update'), findsOneWidget);
      expect(find.text('Your sound'), findsOneWidget);
    });
  });

  test(
    'a bet stays for the day, and the streak ends with a wrong one',
    () async {
      await library.keepPlaylists({
        'discover': [
          Song.fromJson({...song(1, 'A').toJson(), 'match': 70}),
          Song.fromJson({...song(2, 'B').toJson(), 'match': 90}),
        ],
      });
      expect(library.bet!.id, 2);
      expect(library.betStreak, 0);
      library.placeBet();
      expect(library.bet!.id, 2);
      library.vote(library.bet!, Vote.love);
      expect(library.betStreak, 1);
      final saved = Library();
      await saved.load();
      expect(saved.bet!.id, 2);
      expect(saved.betStreak, 1);
      library.vote(library.bet!, Vote.no);
      expect(library.betStreak, 0);
    },
  );

  testWidgets('flips through the playlists', (tester) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Higher'), findsOneWidget);
    });
  });

  testWidgets('a star on the map plays, and a friend’s code makes a blend', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.text('Taste'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Your place in music'));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.byType(MapPage)));
      await tester.pumpAndSettle();
      expect(find.text('You love them'), findsOneWidget);
      await tester.tap(find.byTooltip('Play Tems'));
      await settle(tester);
      expect(player.song!.title, 'Free Mind');
      await tester.tap(find.byTooltip('Close'));
      await settle(tester);
      player.stop();
      await tester.scrollUntilVisible(
        find.text('Blend with a friend'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Blend with a friend'));
      await tester.pumpAndSettle();
      var copied = 'https://example.com';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async =>
            call.method == 'Clipboard.getData' ? {'text': copied} : null,
      );
      await tester.tap(find.text('Paste theirs'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('That isn’t a TuneIQ blend code'), findsOneWidget);
      copied = 'tuneiq1:[[2,"Queen",1]]';
      await tester.tap(find.text('Paste theirs'));
      await tester.pumpAndSettle();
      expect(find.text('Your blend'), findsOneWidget);
      expect(find.text('Ours'), findsOneWidget);
    });
  });

  testWidgets('a pick can be taken out again, and five is the most', (
    tester,
  ) async {
    library.pick([
      for (var i = 20; i < 25; i++) Artist(id: i, name: 'A$i', photo: ''),
    ]);
    await run(tester, () async {
      await tester.tap(find.text('Taste'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Artists and songs you love'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Queen'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('That’s 5'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.byTooltip('Take out A20'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Take out A20'), findsNothing);
    });
  });

  test('an episode is kept only while it is worth going back to', () async {
    final talk = Episode.fromJson(episode(1000, 'Talk'));
    const length = Duration(minutes: 65);
    library.keepPlace(talk, const Duration(seconds: 5), length);
    expect(library.started, isEmpty);
    library.keepPlace(talk, const Duration(minutes: 20), length);
    await pumpEventQueue();
    final saved = Library();
    await saved.load();
    expect(saved.placeIn(talk), const Duration(minutes: 20));
    expect(saved.started.single.episode.audio, 'https://x/1000.mp3');
    expect(episodeTime(talk), '45 min left');
    library.keepPlace(talk, const Duration(minutes: 64, seconds: 50), length);
    expect(library.started, isEmpty);
    expect(episodeTime(talk), '1 h 5 min');
  });

  test('says dates the way people do', () {
    final now = DateTime(2026, 1, 1, 0, 30);
    expect(spokenDate(DateTime(2026, 1, 1, 0, 5), now), 'Today');
    expect(spokenDate(DateTime(2025, 12, 31, 23), now), 'Yesterday');
    expect(spokenDate(DateTime(2025, 5, 3), now), '3 May 2025');
  });

  testWidgets('follows a podcast and goes on where an episode stopped', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.text('Podcasts').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('No match for “zzz”'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear'));
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('The Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(library.podcasts.single.title, 'The Show');
      audio.duration = const Duration(minutes: 65);
      await tester.tap(find.text('First one'));
      await settle(tester);
      expect(audio.urls.last, 'https://x/1000.mp3');
      audio.position = const Duration(minutes: 3);
      await tester.tap(find.byTooltip('30 seconds forward'));
      expect(audio.position, const Duration(minutes: 3, seconds: 30));
      await tester.tap(find.text('First one').last);
      await settle(tester);
      expect(find.byTooltip('Not for me'), findsNothing);
      await tester.tap(find.text('Speed 1×'));
      await settle(tester);
      expect(audio.speed, 1.2);
      await tester.tap(find.byTooltip('Close the player'));
      await settle(tester);
      await tester.tap(find.text('Second'));
      await settle(tester);
      expect(audio.position, Duration.zero);
      expect(library.started.single.episode.title, 'First one');
      await tester.tap(find.text('First one'));
      await settle(tester);
      expect(audio.position, const Duration(minutes: 3, seconds: 30));
      expect(library.votes, isEmpty);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Keep listening'), findsOneWidget);
      expect(find.text('You follow'), findsOneWidget);
    });
    // Songs keep their own speed.
    await runWithClient(() => player.play(songs), backend);
    expect(audio.speed, 1);
  });

  testWidgets('says why a mix cannot go to Spotify', (tester) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.text('All 3 songs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to Spotify'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('This build has no Spotify app ID yet'), findsOneWidget);
    });
  });

  testWidgets(
    'plays the mix, skips songs without a preview, goes on by itself',
    (tester) async {
      final log = <Request>[];
      library.pick([tems]);
      await run(tester, () async {
        await tester.tap(find.byTooltip('Play all'));
        await settle(tester);
        expect(player.song!.title, 'Free Mind');
        expect(find.byTooltip('Pause'), findsNWidgets(2));
        audio.finish();
        await settle(tester);
        expect(player.song!.title, 'Me & U');
        expect(audio.urls.last, 'https://x/songs/12/preview');
        audio.finish();
        await settle(tester);
        expect(player.playing, isFalse);
        // The next song's link was ready, not asked twice.
        expect(
          log.where((r) => r.url.path == '/songs/12/preview'),
          hasLength(1),
        );
      }, client: backend(log: log));
    },
  );

  testWidgets('the player opens the artist, and back returns home', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.byTooltip('Play all'));
      await settle(tester);
      await tester.tap(find.text('Free Mind').last);
      await settle(tester);
      expect(find.text('Preview from Deezer'), findsOneWidget);
      await tester.tap(find.text('Tems').last);
      await settle(tester);
      expect(find.text('Similar artists'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Your sound'), findsOneWidget);
    });
  });

  testWidgets('searches, saves a song and mixes from the saved ones', (
    tester,
  ) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'free');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save Free Mind'));
      await tester.tap(find.text('Saved').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove Free Mind'), findsOneWidget);
      await tester.tap(find.text('Make a mix from these'));
      await tester.pumpAndSettle();
      expect(find.text('Mix from your saved songs'), findsOneWidget);
    });
  });

  testWidgets('a mix is made from Home, kept, and can be deleted', (
    tester,
  ) async {
    final log = <Request>[];
    library.pick([tems]);
    await run(tester, client: backend(log: log), () async {
      expect(find.text('Your mixes'), findsNothing);
      await tester.tap(find.text('Make a mix'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tems').last);
      await tester.tap(find.text('Queen'));
      // A search shows artists and songs together.
      await tester.enterText(find.byType(TextField), 'free');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Queen'), findsOneWidget);
      await tester.tap(find.text('Free Mind'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make mix'));
      await tester.pumpAndSettle();
      expect(find.text('Name your mix'), findsOneWidget);
      expect(find.text('Tems, Queen and Free Mind'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, ' ');
      await tester.pump();
      await tester.tap(find.text('Make mix').last);
      await tester.pumpAndSettle();
      expect(find.text('Name your mix'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Sunday');
      await tester.pump();
      await tester.tap(find.text('Make mix').last);
      await tester.pumpAndSettle();
      expect(find.text('Sunday'), findsOneWidget);
      expect(find.text('Add to Spotify'), findsOneWidget);
      // A name another mix has must not replace that one.
      expect(library.freeTitle('Sunday'), 'Sunday 2');
      await tester.tap(find.byTooltip('Rename this mix'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Road trip');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Road trip'), findsOneWidget);
      final asked = log.lastWhere((r) => r.url.path == '/mix').url;
      expect(asked.queryParameters, {'artists': '1,2', 'songs': '10'});
      final saved = Library();
      await saved.load();
      expect(saved.mixes.single.title, 'Road trip');
      expect(saved.mixes.single.songs, hasLength(3));
      expect(saved.taste.map((v) => (v.artist, v.songId, v.value)), [
        ('Tems', 10, Vote.mixed),
        ('Tems', 0, Vote.love),
        ('Tems', 0, Vote.mixed),
        ('Queen', 0, Vote.mixed),
      ]);
      expect(library.outdated, isTrue);
      expect(library.votes, isEmpty);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Your mixes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Saved').last);
      await tester.pumpAndSettle();
      expect(find.text('Your mixes'), findsOneWidget);
      await tester.tap(find.text('Road trip'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete this mix'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing saved yet'), findsOneWidget);
      expect(library.outdated, isFalse);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Road trip'), findsOneWidget);
    });
  });

  testWidgets('makes mixes for the day, and keeps the one you like', (
    tester,
  ) async {
    final log = <Request>[];
    library.pick([tems]);
    await run(tester, client: backend(log: log), () async {
      await tester.scrollUntilVisible(
        find.text('Around Queen'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Tems and Queen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tems and Queen'));
      await tester.pumpAndSettle();
      expect(find.text('Dawn'), findsOneWidget);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(find.text('Keep'), findsNothing);
      expect(library.mixes.single.title, 'Tems and Queen');
      expect(library.outdated, isFalse);
      // A mix of the user's own never gets the name of one of today's.
      expect(library.freeTitle('Around Queen'), 'Around Queen 2');
    });
    expect(log.where((r) => r.url.path == '/daily'), hasLength(1));
    final saved = Library();
    await saved.load();
    expect(saved.daily, hasLength(2));
    expect(saved.stale, isFalse);
    expect(saved.recentSongs, isEmpty);
  });

  for (final online in [true, false]) {
    testWidgets(
      'a new day ${online ? 'renews' : 'offline keeps'} the playlists',
      (tester) async {
        library.pick([tems]);
        await library.keepPlaylists({
          'your_sound': [song(50, 'Yesterday')],
        });
        final prefs = await SharedPreferences.getInstance();
        for (final key in ['playlists_day', 'suggested']) {
          await prefs.setString(
            key,
            prefs
                .getString(key)!
                .replaceAll(RegExp(r'\d{4}-\d\d-\d\d'), '2026-01-01'),
          );
        }
        library = Library();
        await library.load();
        library.onboarded = true;
        expect(library.stale, isTrue);
        expect(library.recentSongs, [50]);

        final log = <Request>[];
        final broken = online ? <String>{} : {'/playlists', '/daily'};
        await run(tester, client: backend(log: log, broken: broken), () async {
          await settle(tester);
          expect(find.text('Your sound'), findsOneWidget);
          expect(find.text('Yesterday'), online ? findsNothing : findsWidgets);
          expect(library.stale, !online);
          expect(library.daily, online ? hasLength(2) : isNull);
        });
        for (final path in ['/playlists', '/daily']) {
          final asked = log.singleWhere((r) => r.url.path == path);
          expect(jsonDecode(asked.body)['recent'], [50]);
        }
      },
    );
  }

  testWidgets('says so when nothing matches', (tester) async {
    library.pick([tems]);
    await run(tester, () async {
      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('No match for “zzz”'), findsOneWidget);
    });
  });

  testWidgets('offers to try again when the backend fails', (tester) async {
    final broken = {'/playlists'};
    library.pick([tems]);
    await run(tester, client: backend(broken: broken), () async {
      expect(find.text('Can’t reach the music'), findsOneWidget);
      broken.clear();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Your sound'), findsOneWidget);
    });
  });

  testWidgets('plays a prepared clip from the phone', (tester) async {
    player = Player(() => audio, (id, link) async => '/clips/$id');
    await runWithClient(() async {
      player.prepare(songs.first);
      await tester.pump();
      await player.play([songs.first]);
      expect(audio.urls, ['/clips/${songs.first.id}']);
      // Used once: the file may be gone the next time.
      await player.play([songs.first]);
      expect(audio.urls.last, startsWith('https://'));
    }, backend);
  });

  testWidgets('says so when a preview fails, and play tries again', (
    tester,
  ) async {
    final broken = {'/songs/'};
    library.pick([tems]);
    await run(tester, client: backend(broken: broken), () async {
      await tester.tap(find.byTooltip('Play all'));
      await settle(tester);
      expect(find.text('Couldn’t play this one'), findsOneWidget);
      broken.clear();
      await tester.tap(find.byTooltip('Play'));
      await settle(tester);
      expect(player.playing, isTrue);
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('is accessible in ${brightness.name} mode', (tester) async {
      final handle = tester.ensureSemantics();
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await run(tester, () async {
        await check();
        await tester.tap(find.text('Pop'));
        await tester.pumpAndSettle();
        await check();
        await tester.tap(find.text('Play the clips'));
        await settle(tester);
        await check();
        player.stop();
        library.pick([tems, queen]);
        library.keepMix((title: 'Tems and Queen', songs: songs, seeds: []));
        await settle(tester);
        await tester.tap(find.byTooltip('Save Free Mind'));
        await tester.tap(find.byTooltip('Play all'));
        await settle(tester);
        await check();
        for (final tab in ['Search', 'Podcasts', 'Taste', 'Saved']) {
          await tester.tap(find.text(tab).last);
          await settle(tester);
          await check();
        }
        await tester.tap(find.text('Taste').last);
        await settle(tester);
        for (final page in [
          'Your place in music',
          'Blend with a friend',
          'Artists and songs you love',
        ]) {
          await tester.ensureVisible(find.text(page));
          await settle(tester);
          await tester.tap(find.text(page));
          await settle(tester);
          await check();
          await tester.tap(find.byTooltip('Close'));
          await settle(tester);
        }
        await tester.tap(find.text('Free Mind').last);
        await settle(tester);
        await check();
        await tester.tap(find.byTooltip('Close the player'));
        await settle(tester);
        await tester.tap(find.text('Podcasts').last);
        await settle(tester);
        await tester.tap(find.text('The Show'));
        await settle(tester);
        await tester.tap(find.text('First one'));
        await settle(tester);
        await check();
        await tester.tap(find.text('First one').last);
        await settle(tester);
        await check();
      });
      library = Library();
      await runWithClient(() async {
        await tester.pumpWidget(MyApp(key: UniqueKey()));
        await settle(tester);
        await settle(tester);
        await check();
        for (final button in ['Get started', 'Next', 'Next']) {
          await tester.tap(find.text(button));
          await settle(tester);
          await check();
        }
      }, () => backend());
      handle.dispose();
    });
  }
}
