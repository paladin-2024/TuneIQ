import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' show runWithClient;

import 'api.dart' as api;
import 'connection.dart';
import 'constants.dart';
import 'home_widgets.dart';
import 'library.dart';
import 'media_controls.dart';
import 'models.dart';
import 'theme.dart';
import 'views/onboarding_page.dart';
import 'views/shell.dart';
import 'views/splash_page.dart';
import 'views/taste_page.dart';

void main() {
  final connection = Connection(racingClient());
  runWithClient(_start, () => connection);
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await library.load();
  await MediaControls.start();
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
  Listing _popular = (artists: [], songs: []);

  /// Loads the pictures of the first pages while the splash is up.
  Future<void> _prepare() async {
    if (library.hasTaste) return;
    await Future.wait([
      for (final genre in genres)
        precacheImage(AssetImage('assets/icons3d/${genre.icon}.png'), context),
      if (!library.onboarded) _prepareWelcome(),
    ]);
  }

  Future<void> _prepareWelcome() async {
    try {
      final popular = await api.genre('popular');
      if (!mounted) return;
      setState(() => _popular = popular);
      await OnboardingPage.precache(context, popular);
    } on Exception {
      // The welcome works without.
    }
  }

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
              ? SplashPage(
                  prepare: _prepare,
                  onDone: () => setState(() => _splash = false),
                )
              : !library.onboarded
              ? OnboardingPage(_popular)
              : library.hasTaste
              ? const Shell()
              : const TastePage(),
        ),
      ),
    );
  }
}
