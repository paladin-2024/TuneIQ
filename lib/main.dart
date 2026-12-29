import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'home_widgets.dart';
import 'library.dart';
import 'theme.dart';
import 'views/onboarding_page.dart';
import 'views/shell.dart';
import 'views/splash_page.dart';
import 'views/taste_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await library.load();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'tuneiq.audio',
    androidNotificationChannelName: 'Now playing',
    androidNotificationIcon: 'drawable/logo_notification',
    androidNotificationOngoing: true,
  );
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    HomeWidgets().start();
  }
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _splash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuneIQ',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: ListenableBuilder(
        listenable: library,
        builder: (context, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: _splash
              ? SplashPage(onDone: () => setState(() => _splash = false))
              : !library.onboarded
              ? const OnboardingPage()
              : library.hasTaste
              ? const Shell()
              : const TastePage(),
        ),
      ),
    );
  }
}
