import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

/// An [AudioPlayer] that only remembers what it was told.
class FakeAudio extends Fake implements AudioPlayer {
  final _states = StreamController<PlayerState>.broadcast();
  final urls = <String>[];
  @override
  double speed = 1;

  @override
  bool playing = false;

  @override
  Duration position = Duration.zero;

  @override
  Duration? duration = const Duration(seconds: 30);

  @override
  Stream<PlayerState> get playerStateStream => _states.stream;

  @override
  Stream<Duration> get positionStream =>
      Stream.value(const Duration(seconds: 9));

  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    urls.add(url);
    position = initialPosition ?? Duration.zero;
    return duration;
  }

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) => setUrl(filePath);

  @override
  Future<void> play() async => _set(true, ProcessingState.ready);

  @override
  Future<void> pause() async => _set(false, ProcessingState.ready);

  @override
  Future<void> seek(Duration? position, {int? index}) async =>
      this.position = position!;

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  /// The song ran out.
  void finish() => _set(true, ProcessingState.completed);

  void _set(bool value, ProcessingState state) {
    playing = value;
    _states.add(PlayerState(value, state));
  }
}
