import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:http/io_client.dart';
import 'package:http/retry.dart';

import 'constants.dart';

/// Opens connections by [_race]; browsers do not let an app choose.
Client racingClient() =>
    kIsWeb ? Client() : IOClient(HttpClient()..connectionFactory = _race);

/// On a bad line one attempt in three hangs for a second or more. So more
/// follow while there is no answer, and the first to get through is used.
Future<ConnectionTask<Socket>> _race(Uri uri, String? proxy, int? port) async {
  if (proxy != null) return Socket.startConnect(proxy, port!);
  const starts = [0, 400, 900];
  final first = Completer<Socket>();
  var failed = 0;
  Future<void> attempt(int start) async {
    await Future<void>.delayed(Duration(milliseconds: start));
    if (first.isCompleted) return;
    try {
      final socket = await Socket.connect(
        uri.host,
        uri.port,
        timeout: const Duration(seconds: 15),
      );
      first.isCompleted ? socket.destroy() : first.complete(socket);
    } on Exception catch (error, stack) {
      if (++failed == starts.length) first.completeError(error, stack);
    }
  }

  starts.forEach(attempt);
  final socket = first.future.then<Socket>(
    (socket) => uri.isScheme('https')
        ? SecureSocket.secure(socket, host: uri.host)
        : socket,
  );
  return ConnectionTask.fromSocket(socket, () {});
}

/// The app's way out, made for slow networks: opening a connection there takes
/// longer than the answer, so they stay open, and what was read is kept.
class Connection extends BaseClient {
  Connection(this._inner);

  static const _fresh = Duration(minutes: 10);
  static const _size = 50;

  final Client _inner;

  /// For what does no harm twice. Spotify would make two playlists.
  late final _again = RetryClient(
    RetryClient(
      _inner,
      retries: 2,
      when: (_) => false,
      whenError: (error, _) => error is ClientException,
    ),
    // An update of the backend takes about ten seconds.
    retries: 6,
    when: (response) => const {500, 502, 503}.contains(response.statusCode),
  );
  final _kept = <Uri, (DateTime, Response)>{};

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final url = request.url;
    if (!'$url'.startsWith(apiUrl)) {
      return (request.method == 'GET' ? _again : _inner).send(request);
    }
    // Preview links expire, and a mix is another one each time.
    if (request.method != 'GET' ||
        url.path.endsWith('/preview') ||
        url.path.endsWith('/mix')) {
      return _again.send(request);
    }
    final kept = _kept[url];
    final Response response;
    if (kept != null && DateTime.now().difference(kept.$1) < _fresh) {
      response = kept.$2;
    } else {
      response = await Response.fromStream(await _again.send(request));
      if (response.statusCode == 200) {
        _kept.remove(url);
        if (_kept.length == _size) _kept.remove(_kept.keys.first);
        _kept[url] = (DateTime.now(), response);
      }
    }
    return StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }

  /// `get` and `post` close their client after each request.
  @override
  void close() {}
}
