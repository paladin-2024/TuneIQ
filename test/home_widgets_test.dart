import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:music_recommendation_system_frontend/home_widgets.dart';
import 'package:music_recommendation_system_frontend/library.dart';
import 'package:music_recommendation_system_frontend/models.dart';
import 'package:music_recommendation_system_frontend/player.dart';
import 'package:music_recommendation_system_frontend/widgets/add_widget_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_audio.dart';

void main() {
  testWidgets('a widget can be added from the app', (tester) async {
    final asked = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('tuneiq/widgets'),
      (call) async {
        asked.add(call.arguments);
        return call.arguments == 'bet';
      },
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AddWidgetButton())),
    );
    for (final widget in ['Today’s bet', 'Now playing']) {
      expect(find.textContaining('Hold an empty spot'), findsNothing);
      await tester.tap(find.text('Add a home screen widget'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(widget));
      await tester.pumpAndSettle();
    }
    expect(asked, ['bet', 'playing']);
    expect(find.textContaining('Hold an empty spot'), findsOneWidget);
  });

  testWidgets('the widgets follow the player and the bet, and their button '
      'works', (tester) async {
    SharedPreferences.setMockInitialValues({});
    library = Library();
    player = Player(FakeAudio.new);
    const channel = MethodChannel('tuneiq/widgets');
    final sent = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => sent.add(call),
    );
    HomeWidgets().start();
    expect(sent, isEmpty);

    const talk = Song(
      id: 1,
      title: 'Talk',
      artist: 'Queen',
      artistId: 2,
      cover: '',
    );
    await runWithClient(
      () => player.play([talk]),
      () => MockClient((_) async => Response('{"url":"https://x/1"}', 200)),
    );
    await tester.pump();
    expect(sent.last.arguments, {
      'title': 'Talk',
      'line': 'Queen',
      'cover': '',
      'playing': true,
    });
    final before = sent.length;
    await player.seek(Duration.zero);
    expect(sent, hasLength(before));

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('toggle')),
      (_) {},
    );
    await tester.pump();
    expect((sent.last.arguments as Map)['playing'], isFalse);
    player.stop();
    expect(sent.last.arguments, isNull);

    const song = Song(
      id: 5,
      title: 'Bet',
      artist: 'Tems',
      artistId: 1,
      cover: '',
      match: 90,
    );
    await library.keepPlaylists({
      'discover': [song],
    });
    expect(sent.last.method, 'bet');
    expect((sent.last.arguments as Map)['line'], 'Tems');
    library.vote(song, Vote.no);
    expect((sent.last.arguments as Map)['line'], 'You won this one');
  });
}
