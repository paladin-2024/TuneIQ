import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../widgets/mini_player.dart';
import 'home_page.dart';
import 'podcasts_page.dart';
import 'saved_page.dart';
import 'search_page.dart';
import 'taste_tab.dart';

/// Five tabs that each keep their own history, with the player under them.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _tabs = [
    (label: 'Home', icon: HugeIcons.strokeRoundedHome03, page: HomePage()),
    (
      label: 'Search',
      icon: HugeIcons.strokeRoundedSearch01,
      page: SearchPage(),
    ),
    (
      label: 'Podcasts',
      icon: HugeIcons.strokeRoundedPodcast,
      page: PodcastsPage(),
    ),
    (label: 'Taste', icon: HugeIcons.strokeRoundedStars, page: TasteTab()),
    (label: 'Saved', icon: HugeIcons.strokeRoundedFavourite, page: SavedPage()),
  ];

  final _navigators = [for (final _ in _tabs) GlobalKey<NavigatorState>()];
  int _tab = 0;

  NavigatorState get _navigator => _navigators[_tab].currentState!;

  void _select(int tab) {
    if (tab == _tab) _navigator.popUntil((route) => route.isFirst);
    setState(() => _tab = tab);
  }

  void _back() {
    if (_navigator.canPop()) {
      _navigator.pop();
    } else if (_tab != 0) {
      _select(0);
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
    child: Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          for (final (i, tab) in _tabs.indexed)
            Navigator(
              key: _navigators[i],
              onGenerateRoute: (_) =>
                  MaterialPageRoute(builder: (_) => tab.page),
            ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MiniPlayer(
            onOpen: (page) =>
                _navigator.push(MaterialPageRoute(builder: (_) => page)),
          ),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _select,
            destinations: [
              for (final tab in _tabs)
                NavigationDestination(
                  label: tab.label,
                  icon: HugeIcon(
                    icon: tab.icon,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
