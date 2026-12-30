import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/sky.dart';
import 'blend_page.dart';
import 'map_page.dart';
import 'pick_page.dart';
import 'taste_page.dart';

/// What the app has learned, how well it does, and ways to teach it.
class TasteTab extends StatelessWidget {
  const TasteTab({super.key});

  @override
  Widget build(BuildContext context) {
    void full(Widget page) => Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => page));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Text('Your taste', style: display(30)),
              const SizedBox(height: 28),
              const _Score(),
              const SizedBox(height: 32),
              _MapCard(onOpen: () => full(const MapPage())),
              const SizedBox(height: 24),
              _Row(
                icon: HugeIcons.strokeRoundedHeadphones,
                title: 'Judge more clips',
                text: 'Ten more, chosen to fill the gaps',
                onTap: () => full(const TastePage()),
              ),
              _Row(
                icon: HugeIcons.strokeRoundedUserMultiple,
                title: 'Blend with a friend',
                text: 'One playlist you should both like',
                onTap: () => full(const BlendPage()),
              ),
              _Row(
                icon: HugeIcons.strokeRoundedFavourite,
                title: 'Artists and songs you love',
                text: 'Tell the app directly',
                onTap: () => full(const PickPage()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One mark per judged prediction, gold when the app was right. It also says so
/// when it does badly.
class _Score extends StatelessWidget {
  const _Score();

  static const _enough = 5;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (:right, :total) = library.score;
    final share = total == 0 ? 0 : right / total;
    final results = library.results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (total < _enough)
          Text('Still learning', style: display(38))
        else
          Text('$right of $total right', style: display(44)),
        const SizedBox(height: 8),
        Text(
          total < _enough
              ? 'Judge ${_enough - total} more songs from your playlists, and '
                    'this shows how often the app guessed you right.'
              : share >= 0.75
              ? 'It knows you well. Turn up “surprising” on Home.'
              : share >= 0.5
              ? 'Better than a coin toss. Every song you judge helps.'
              : 'It’s getting you wrong. Judge a few more clips to correct it.',
          style: TextStyle(
            fontSize: 16,
            height: 1.4,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        ExcludeSemantics(
          child: Row(
            spacing: 4,
            children: [
              for (var i = 0; i < Library.recent; i++)
                Expanded(
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: i >= results.length
                          ? colors.surfaceContainerHigh
                          : results[i]
                          ? gold
                          : colors.onSurfaceVariant,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Your last ${Library.recent} songs. Gold means it was right.',
          style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _MapCard extends StatefulWidget {
  final VoidCallback onOpen;

  const _MapCard({required this.onOpen});

  @override
  State<_MapCard> createState() => _MapCardState();
}

class _MapCardState extends State<_MapCard> {
  /// The card works without: it is a button first.
  Sky? _sky;

  @override
  void initState() {
    super.initState();
    api
        .map(library.taste)
        .then((sky) {
          if (mounted) setState(() => _sky = sky);
        })
        .onError<Exception>((_, _) {});
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: darkTheme,
    child: Material(
      color: skyColor,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpen,
        child: SizedBox(
          height: 260,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_sky case final sky?)
                ExcludeSemantics(
                  child: CustomPaint(
                    painter: SkyPainter(sky, loved: library.lovedArtists),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.55, 0.9],
                    colors: [Color(0x00101114), Color(0xF2101114)],
                  ),
                ),
              ),
              const Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: _MapTitle(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _MapTitle extends StatelessWidget {
  const _MapTitle();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          'Your place in music',
          style: display(22).copyWith(color: darkTheme.colorScheme.onSurface),
        ),
      ),
      HugeIcon(
        icon: HugeIcons.strokeRoundedArrowRight02,
        color: darkTheme.colorScheme.onSurface,
      ),
    ],
  );
}

class _Row extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  const _Row({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      onTap: onTap,
      leading: HugeIcon(icon: icon, color: colors.onSurface, size: 26),
      title: Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        text,
        style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
      ),
      trailing: HugeIcon(
        icon: HugeIcons.strokeRoundedArrowRight01,
        color: colors.onSurfaceVariant,
        size: 20,
      ),
    );
  }
}
