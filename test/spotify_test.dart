import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:music_recommendation_system_frontend/models.dart';
import 'package:music_recommendation_system_frontend/spotify.dart';

Song song(int id, String title) =>
    Song(id: id, title: title, artist: 'Tems', artistId: 1, cover: '');

void main() {
  late Uri page;

  Future<String> signIn(Uri uri) async {
    page = uri;
    return 'tuneiq://spotify?code=abc&state=${uri.queryParameters['state']}';
  }

  Future<({Uri link, int added})?> add(
    Spotify spotify,
    Response? Function(Request) respond, [
    int songs = 2,
  ]) => runWithClient(
    () => spotify.addPlaylist('Your mix', [
      for (var i = 0; i < songs; i++) song(i, i == 1 ? 'Rare' : 'Song $i'),
    ]),
    () => MockClient(
      (request) async =>
          respond(request) ??
          Response(
            jsonEncode(switch (request.url.path) {
              '/api/token' => {'access_token': 'T', 'expires_in': 3600},
              '/v1/search' => {
                'tracks': {
                  'items': [
                    {
                      'uri':
                          'spotify:track:${request.url.queryParameters['q']}',
                      'artists': [
                        {
                          'name':
                              request.url.queryParameters['q']!.contains('Rare')
                              ? 'A cover band'
                              : 'TEMS',
                        },
                      ],
                    },
                  ],
                },
              },
              '/v1/me/playlists' => {
                'id': 'P',
                'external_urls': {'spotify': 'https://open.spotify.com/P'},
              },
              _ => {'snapshot_id': 'S'},
            }),
            201,
          ),
    ),
  );

  test(
    'signs in, then makes a private playlist of the songs it finds',
    () async {
      final sent = <Request>[];
      final result = await add(Spotify(clientId: 'id', signIn: signIn), (r) {
        sent.add(r);
        return r.url.path == '/api/token'
            ? Response('{"access_token": "T", "expires_in": 3600}', 200)
            : null;
      });
      expect(result!.added, 1);
      expect('${result.link}', 'https://open.spotify.com/P');

      final token = sent.first.bodyFields;
      expect(
        page.queryParameters['code_challenge'],
        base64Url
            .encode(sha256.convert(ascii.encode(token['code_verifier']!)).bytes)
            .replaceAll('=', ''),
      );
      expect(token['redirect_uri'], page.queryParameters['redirect_uri']);
      final playlist = sent.firstWhere((r) => r.url.path == '/v1/me/playlists');
      expect(playlist.headers['Authorization'], 'Bearer T');
      expect(jsonDecode(playlist.body), containsPair('public', false));
      expect(sent.last.url.path, '/v1/playlists/P/items');
      expect(jsonDecode(sent.last.body)['uris'], [
        'spotify:track:track:Song 0 artist:Tems',
      ]);
    },
  );

  test('adds nothing when the user closes the sign-in page', () async {
    final spotify = Spotify(
      clientId: 'id',
      signIn: (_) => throw PlatformException(code: 'CANCELED'),
    );
    expect(await add(spotify, (_) => fail('no request')), isNull);
  });

  test('refuses an answer to another sign-in', () {
    final spotify = Spotify(
      clientId: 'id',
      signIn: (_) async => 'tuneiq://spotify?code=abc&state=other',
    );
    expect(
      add(spotify, (_) => fail('no request')),
      throwsA(isA<SpotifyException>()),
    );
  });

  test('waits when Spotify is busy, and explains a refused account', () async {
    var busy = true;
    final spotify = Spotify(clientId: 'id', signIn: signIn);
    Response? respond(Request r) {
      if (r.url.path == '/api/token') {
        return Response('{"access_token": "T", "expires_in": 3600}', 200);
      }
      if (r.url.path == '/v1/me/playlists') return Response('', 403);
      if (!busy) return null;
      busy = false;
      return Response('', 429, headers: {'retry-after': '0'});
    }

    await expectLater(
      add(spotify, respond, 1),
      throwsA(
        isA<SpotifyException>().having(
          (e) => e.message,
          'message',
          contains('allowed this account'),
        ),
      ),
    );
    expect(busy, isFalse);
  });
}
