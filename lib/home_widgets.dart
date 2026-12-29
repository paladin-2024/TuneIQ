import 'dart:convert';

import 'package:flutter/services.dart';

import 'library.dart';
import 'player.dart';

/// Tells Android's home screen widgets what to show, and does what their
/// button asks. The other side is `Widgets.java`.
class HomeWidgets {
  static const _android = MethodChannel('tuneiq/widgets');

  final _sent = <String, String>{};

  void start() {
    _android.setMethodCallHandler((call) async {
      if (call.method == 'toggle') await player.toggle();
    });
    player.addListener(_update);
    library.addListener(_update);
    _update();
  }

  /// Android asks the user where to put it. False when their home screen does
  /// not let apps do this.
  static Future<bool> add(String widget) async =>
      await _android.invokeMethod<bool>('add', widget) ?? false;

  void _update() {
    if (player.song case final song?) {
      _send('playing', {
        'title': song.title,
        'line': song.artist,
        'cover': song.cover,
        'playing': player.playing,
      });
    } else if (_sent.containsKey('playing')) {
      _send('playing', null);
    }
    if (library.bet case final bet?) {
      _send('bet', {
        'title': bet.title,
        'line': switch (library.opinion(bet)) {
          1 => 'It was right',
          -1 => 'You won this one',
          _ when library.showsMatch => '${bet.match}% sure you’ll love it',
          _ => bet.artist,
        },
        'cover': bet.cover,
        'day': library.betDay,
      });
    }
  }

  /// Only when something changed: the player reports several times a second.
  void _send(String widget, Map<String, Object?>? content) {
    final key = jsonEncode(content);
    if (_sent[widget] == key) return;
    _sent[widget] = key;
    _android.invokeMethod<void>(widget, content).ignore();
  }
}
