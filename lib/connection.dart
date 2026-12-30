import 'package:http/http.dart';
import 'package:http/retry.dart';

import 'constants.dart';

/// The app's way out, made for slow networks: opening a connection there takes
/// longer than the answer, so they stay open, and what was read is kept.
class Connection extends BaseClient {
  Connection(this._inner);

  static const _fresh = Duration(minutes: 10);
  static const _size = 50;

  final Client _inner;

  /// Asking the backend twice does no harm. Spotify would make two playlists.
  late final _backend = RetryClient(
    _inner,
    retries: 2,
    whenError: (error, _) => error is ClientException,
  );
  final _kept = <Uri, (DateTime, Response)>{};

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final url = request.url;
    if (!'$url'.startsWith(apiUrl)) return _inner.send(request);
    // Preview links expire, and a mix is another one each time.
    if (request.method != 'GET' ||
        url.path.endsWith('/preview') ||
        url.path.endsWith('/mix')) {
      return _backend.send(request);
    }
    final kept = _kept[url];
    final Response response;
    if (kept != null && DateTime.now().difference(kept.$1) < _fresh) {
      response = kept.$2;
    } else {
      response = await Response.fromStream(await _backend.send(request));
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
