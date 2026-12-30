import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:music_recommendation_system_frontend/connection.dart';
import 'package:music_recommendation_system_frontend/constants.dart';

void main() {
  test('keeps pages, but asks again for links, mixes and answers', () async {
    final asked = <String>[];
    final connection = Connection(
      MockClient((request) async {
        asked.add(request.url.path);
        final broken = request.url.path == '/genres/rock';
        return Response('${asked.length}', broken ? 502 : 200);
      }),
    );
    Future<String> get(String path) async =>
        (await connection.get(Uri.parse('$apiUrl$path'))).body;

    expect([await get('/artists/1'), await get('/artists/1')], ['1', '1']);
    expect(await get('/artists/2'), '2');
    for (final path in ['/songs/1/preview', '/mix?songs=1', '/genres/rock']) {
      expect(await get(path), isNot(await get(path)), reason: path);
    }
    final before = asked.length;
    await connection.post(Uri.parse('$apiUrl/playlists'));
    await connection.post(Uri.parse('$apiUrl/playlists'));
    expect(asked, hasLength(before + 2));
  });

  test('tries again on the backend, never on Spotify', () async {
    var asked = 0;
    final connection = Connection(
      MockClient((request) async {
        if (++asked == 1) throw ClientException('Connection closed');
        return Response(request.body, 200);
      }),
    );
    final answer = await connection.post(
      Uri.parse('$apiUrl/playlists'),
      body: 'votes',
    );
    expect((answer.body, asked), ('votes', 2));

    asked = 0;
    final playlist = Uri.parse('https://api.spotify.com/v1/me/playlists');
    await expectLater(
      connection.post(playlist),
      throwsA(isA<ClientException>()),
    );
    expect(asked, 1);
  });
}
