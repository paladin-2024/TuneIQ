import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:music_recommendation_system_frontend/library.dart';
import 'package:music_recommendation_system_frontend/media_controls.dart';
import 'package:music_recommendation_system_frontend/models.dart';
import 'package:music_recommendation_system_frontend/player.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

void main() {
  testWidgets('the controls follow the player and work it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    library = Library();
    final audio = FakeAudio();
    player = Player(() => audio);
    final controls = MediaControls();
    var asked = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('tuneiq/notifications'),
      (_) async => asked++,
    );
    List<MediaAction> shown() => [
      for (final c in controls.playbackState.value.controls) c.action,
    ];
    Song song(int id) =>
        Song(id: id, title: 'S$id', artist: 'Tems', artistId: 1, cover: '');

    await runWithClient(
      () => player.play([song(1), song(2)]),
      () => MockClient((_) async => Response('{"url":"https://x/1"}', 200)),
    );
    await tester.pump();
    expect(controls.mediaItem.value!.title, 'S1');
    expect(shown(), [MediaAction.pause, MediaAction.skipToNext]);
    await controls.pause();
    await tester.pump();
    expect(player.playing, isFalse);
    expect(shown(), [MediaAction.play, MediaAction.skipToNext]);

    await runWithClient(
      controls.skipToNext,
      () => MockClient((_) async => Response('{"url":"https://x/2"}', 200)),
    );
    await tester.pump();
    expect(controls.mediaItem.value!.title, 'S2');
    expect(asked, 1);
    expect(shown(), [MediaAction.skipToPrevious, MediaAction.pause]);

    await player.play([
      Episode.fromJson({
        'id': 3,
        'title': 'Talk',
        'podcast': 'The Show',
        'podcast_id': 7,
        'cover': '',
        'audio': 'https://x/3.mp3',
        'about': '',
        'date': '',
        'seconds': 60,
      }),
    ]);
    await tester.pump();
    expect(shown(), [
      MediaAction.rewind,
      MediaAction.pause,
      MediaAction.fastForward,
    ]);
    audio.duration = const Duration(seconds: 60);
    await controls.fastForward();
    expect(
      controls.playbackState.value.updatePosition,
      const Duration(seconds: 30),
    );

    await controls.stop();
    expect(
      controls.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
  });
}
