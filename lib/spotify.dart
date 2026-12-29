import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart';

import 'models.dart';

var spotify = Spotify();

/// [message] is written for the user.
class SpotifyException implements Exception {
  final String message;

  const SpotifyException(this.message);
}

/// Saves mixes as private playlists in the user's own Spotify account.
class Spotify {
  static const _redirect = 'tuneiq://spotify';

  /// From developer.spotify.com. It is public, unlike a client secret, which
  /// this kind of sign-in (PKCE) does not use.
  final String clientId;

  /// Opens the sign-in page and returns the link it ends on.
  final Future<String> Function(Uri page) signIn;

  /// Only kept while the app runs: Spotify remembers the permission, so signing
  /// in again takes no typing.
  String? _token;
  DateTime _expires = DateTime(0);

  Spotify({
    this.clientId = const String.fromEnvironment('SPOTIFY_CLIENT_ID'),
    this.signIn = _browser,
  });

  static Future<String> _browser(Uri page) =>
      FlutterWebAuth2.authenticate(url: '$page', callbackUrlScheme: 'tuneiq');

  /// Null when the user closes the sign-in page.
  Future<({Uri link, int added})?> addPlaylist(
    String name,
    List<Song> songs,
  ) async {
    if (clientId.isEmpty) {
      throw const SpotifyException('This build has no Spotify app ID yet');
    }
    if (DateTime.now().isAfter(_expires) && !await _signIn()) return null;

    final uris = <String>{};
    for (var i = 0; i < songs.length; i += 5) {
      final found = await Future.wait(songs.skip(i).take(5).map(_find));
      uris.addAll(found.nonNulls);
    }
    if (uris.isEmpty) {
      throw const SpotifyException('Spotify has none of these songs');
    }
    final playlist = await _call(
      'POST',
      '/me/playlists',
      body: {'name': name, 'public': false, 'description': 'Made with TuneIQ'},
    );
    // Spotify takes 100 songs at a time.
    for (var i = 0; i < uris.length; i += 100) {
      await _call(
        'POST',
        '/playlists/${playlist['id']}/items',
        body: {'uris': uris.skip(i).take(100).toList()},
      );
    }
    return (
      link: Uri.parse(playlist['external_urls']['spotify']),
      added: uris.length,
    );
  }

  Future<bool> _signIn() async {
    final random = Random.secure();
    String secret() => base64Url
        .encode(List.generate(48, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    final verifier = secret(), state = secret();
    final String answer;
    try {
      answer = await signIn(
        Uri.https('accounts.spotify.com', '/authorize', {
          'client_id': clientId,
          'response_type': 'code',
          'redirect_uri': _redirect,
          'state': state,
          'scope': 'playlist-modify-private',
          'code_challenge_method': 'S256',
          'code_challenge': base64Url
              .encode(sha256.convert(ascii.encode(verifier)).bytes)
              .replaceAll('=', ''),
        }),
      );
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return false;
      throw const SpotifyException('Couldn’t open the Spotify sign-in page');
    }
    final result = Uri.parse(answer).queryParameters;
    if (result['error'] == 'access_denied') return false;
    if (result['state'] != state || result['code'] == null) {
      throw const SpotifyException('Spotify sign-in failed. Try again.');
    }
    final response = await post(
      Uri.https('accounts.spotify.com', '/api/token'),
      body: {
        'grant_type': 'authorization_code',
        'code': result['code'],
        'redirect_uri': _redirect,
        'client_id': clientId,
        'code_verifier': verifier,
      },
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw const SpotifyException('Spotify sign-in failed. Try again.');
    }
    final token = jsonDecode(response.body);
    _token = token['access_token'];
    _expires = DateTime.now().add(Duration(seconds: token['expires_in'] - 60));
    return true;
  }

  /// The song's Spotify address, or null when only other artists have it.
  Future<String?> _find(Song song) async {
    String clean(String text) => text.replaceAll(RegExp(r'\(.*?\)|["“”:]'), '');
    final found = await _call(
      'GET',
      '/search',
      query: {
        'type': 'track',
        'q': 'track:${clean(song.title)} artist:${clean(song.artist)}',
      },
    );
    for (final track in found['tracks']['items']) {
      if ((track['artists'] as List).any(
        (artist) => _same(artist['name'], song.artist),
      )) {
        return track['uri'];
      }
    }
    return null;
  }

  static bool _same(String a, String b) {
    String plain(String text) => text.toLowerCase().replaceAll(
      RegExp(r'[^\p{L}\p{N}]', unicode: true),
      '',
    );
    return plain(a) == plain(b);
  }

  Future<Map> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Map? body,
  }) async {
    for (var attempt = 1; ; attempt++) {
      final request = Request(
        method,
        Uri.https('api.spotify.com', '/v1$path', query),
      )..headers['Authorization'] = 'Bearer $_token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final client = Client();
      final Response response;
      try {
        response = await client
            .send(request)
            .then(Response.fromStream)
            .timeout(const Duration(seconds: 20));
      } finally {
        client.close();
      }
      final status = response.statusCode;
      if (status < 300) return jsonDecode(utf8.decode(response.bodyBytes));
      final wait = int.tryParse(response.headers['retry-after'] ?? '') ?? 2;
      if (status == 429 && attempt < 4 && wait <= 10) {
        await Future.delayed(Duration(seconds: wait));
        continue;
      }
      if (status == 401) _expires = DateTime(0);
      throw SpotifyException(switch (status) {
        401 => 'Spotify signed you out. Try again.',
        403 => 'Spotify hasn’t allowed this account to use TuneIQ',
        429 => 'Spotify is busy. Try again in a few minutes.',
        _ => 'Spotify answered with an error. Try again.',
      });
    }
  }
}
