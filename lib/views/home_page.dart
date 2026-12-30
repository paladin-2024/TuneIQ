import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/add_widget_button.dart';
import '../widgets/artwork.dart';
import '../widgets/daily_bet.dart';
import '../widgets/loader.dart';
import '../widgets/logo.dart';
import '../widgets/message.dart';
import '../widgets/mix_row.dart';
import '../widgets/record_cover.dart';
import '../widgets/skeleton.dart';
import '../widgets/song_tile.dart';
import '../widgets/spotify_button.dart';
import 'collection_page.dart';
import 'pick_page.dart';

/// The backend's names, in the order of the crate.
const _names = {
  'your_sound': ('Your sound', 'Closest to what you love'),
  'new_for_you': ('New for you', 'Released in the last year'),
  'discover': ('Discover', 'Artists you haven’t judged yet'),
  'hidden_gems': ('Hidden gems', 'Little known, and still your taste'),
  'throwbacks': ('Throwbacks', 'Ten years old or more'),
};

/// The five playlists, flipped through like records in a crate.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _busy = false;

  Future<Playlists> _load() async {
    final kept = library.playlists;
    if (kept != null && !_busy) {
      library.placeBet();
      return kept;
    }
    try {
      final fresh = await api.playlists(
        library.taste,
        library.adventure,
        library.recentSongs,
      );
      library.keepPlaylists(fresh);
      return fresh;
    } on Exception {
      if (kept == null) rethrow;
      return kept;
    }
  }

  /// The old playlists stay up while the new ones are made.
  Future<void> _update(Future<void> Function() reload) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final before = library.playlists;
    await reload();
    if (!mounted) return;
    if (identical(before, library.playlists)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Couldn’t update. These are your last playlists.'),
        ),
      );
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Loader(
      load: _load,
      skeleton: const Skeleton.home(),
      builder: (playlists, reload) {
        final lists = [
          for (final MapEntry(:key, value: (title, about)) in _names.entries)
            if (playlists[key] case final songs? when songs.isNotEmpty)
              (title: title, about: about, songs: songs),
        ];
        if (lists.isEmpty) {
          return Message(
            icon: 'star',
            title: 'Not enough to go on yet',
            text: 'Judge a few more clips in Taste, then try again.',
            action: 'Try again',
            onAction: () => _update(reload),
          );
        }
        return RefreshIndicator(
          onRefresh: () => _update(reload),
          child: _Crate(lists, busy: _busy, onUpdate: () => _update(reload)),
        );
      },
    ),
  );
}

typedef _Playlist = ({String title, String about, List<Song> songs});

class _Crate extends StatefulWidget {
  final List<_Playlist> lists;
  final bool busy;
  final Future<void> Function() onUpdate;

  const _Crate(this.lists, {required this.busy, required this.onUpdate});

  @override
  State<_Crate> createState() => _CrateState();
}

class _CrateState extends State<_Crate> {
  static const _shown = 5;

  final _sleeves = PageController(viewportFraction: 0.74);
  int _front = 0;
  bool _mixing = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // While music plays, the app can stay open for days.
    _lifecycle = AppLifecycleListener(onResume: _renew);
    WidgetsBinding.instance.addPostFrameCallback((_) => _renew());
  }

  /// Makes the playlists and mixes of a new day.
  Future<void> _renew() async {
    if (_mixing || !library.stale && library.daily != null) return;
    setState(() => _mixing = true);
    // One after the other: Deezer only takes so many requests at a time.
    if (library.stale) await widget.onUpdate();
    if (library.daily == null) {
      try {
        await library.keepDaily(
          await api.dailyMixes(library.taste, library.recentSongs),
        );
      } on Exception {
        // Home works without, and tries again when the app is opened.
      }
    }
    if (mounted) setState(() => _mixing = false);
  }

  @override
  void didUpdateWidget(_Crate old) {
    super.didUpdateWidget(old);
    _front = _front.clamp(0, widget.lists.length - 1);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _sleeves.dispose();
    super.dispose();
  }

  void _open(_Playlist list) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CollectionPage(
        title: list.title,
        load: () async => (artists: <Artist>[], songs: list.songs),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = widget.lists[_front];
    return ListenableBuilder(
      listenable: Listenable.merge([player, library]),
      builder: (context, _) {
        final playing = list.songs.any((s) => s.id == player.song?.id)
            ? player.song
            : null;
        return ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Stack(
              children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: SizedBox.expand(
                      key: ValueKey(_front),
                      child: Backdrop((playing ?? list.songs.first).cover),
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        // With large text the button goes to its own line.
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            runSpacing: 8,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 10,
                                children: [
                                  const Logo(size: 30),
                                  Text('TuneIQ', style: display(20)),
                                ],
                              ),
                              const _MakeMix(),
                            ],
                          ),
                        ),
                      ),
                      _records(playing),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 6,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(list.title, style: display(36)),
                                  ),
                                  Text(
                                    list.about,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            PlayAllButton(list.songs),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.busy || library.outdated)
              _Outdated(busy: widget.busy, onUpdate: widget.onUpdate),
            for (var i = 0; i < list.songs.length && i < _shown; i++)
              SongTile(list.songs, i),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: () => _open(list),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    child: Text('All ${list.songs.length} songs'),
                  ),
                  SpotifyButton(
                    key: ValueKey(list.title),
                    name: list.title,
                    songs: list.songs,
                  ),
                ],
              ),
            ),
            DailyMixes(busy: _mixing),
            const MixRow(),
            const DailyBet(),
            const SizedBox(height: 36),
            _Dial(enabled: !widget.busy, onChanged: widget.onUpdate),
            if (defaultTargetPlatform == TargetPlatform.android && !kIsWeb)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 32, 20, 0),
                child: AddWidgetButton(),
              ),
          ],
        );
      },
    );
  }

  Widget _records(Song? playing) => LayoutBuilder(
    builder: (context, box) {
      final size = (box.maxWidth * 0.62).clamp(0.0, 320.0);
      return SizedBox(
        height: size + 12,
        child: PageView.builder(
          controller: _sleeves,
          padEnds: false,
          clipBehavior: Clip.none,
          itemCount: widget.lists.length,
          onPageChanged: (page) => setState(() => _front = page),
          itemBuilder: (context, i) {
            final front = i == _front;
            final cover = front && playing != null
                ? playing.cover
                : widget.lists[i].songs.first.cover;
            return Semantics(
              button: true,
              label: front
                  ? 'Open ${widget.lists[i].title}'
                  : 'Show ${widget.lists[i].title}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => front
                    ? _open(widget.lists[i])
                    : _sleeves.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: AnimatedScale(
                    scale: front ? 1 : 0.86,
                    alignment: Alignment.centerLeft,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OverflowBox(
                        maxWidth: double.infinity,
                        alignment: Alignment.centerLeft,
                        child: RecordCover(
                          cover,
                          size: size,
                          playing: front && player.playing && playing != null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

class _MakeMix extends StatelessWidget {
  const _MakeMix();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return FilledButton.icon(
      onPressed: () => makeMix(context),
      style: FilledButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.12),
        foregroundColor: color,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
      ),
      icon: HugeIcon(
        icon: HugeIcons.strokeRoundedAdd01,
        color: color,
        size: 20,
      ),
      label: const Text('Make a mix'),
    );
  }
}

/// During the day the playlists only change when asked, never under the user's
/// finger.
class _Outdated extends StatelessWidget {
  final bool busy;
  final VoidCallback onUpdate;

  const _Outdated({required this.busy, required this.onUpdate});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                busy
                    ? 'Making your playlists again'
                    : 'Your taste has changed since these were made.',
                style: const TextStyle(fontSize: 15, height: 1.3),
              ),
            ),
            const SizedBox(width: 12),
            busy
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: gold,
                      ),
                    ),
                  )
                : FilledButton(
                    onPressed: onUpdate,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 48),
                    ),
                    child: const Text('Update'),
                  ),
          ],
        ),
      ),
    ),
  );
}

/// From familiar to surprising, for all five playlists.
class _Dial extends StatefulWidget {
  final bool enabled;
  final VoidCallback onChanged;

  const _Dial({required this.enabled, required this.onChanged});

  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> {
  double _value = library.adventure;

  String get _words => switch (_value) {
    < 0.2 => 'Only what you know you like',
    < 0.45 => 'Mostly familiar',
    < 0.7 => 'Half familiar, half new',
    < 0.9 => 'Mostly surprises',
    _ => 'Take me anywhere',
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('How far should it go?', style: display(20)),
          ),
          const SizedBox(height: 6),
          Text(
            _words,
            style: TextStyle(fontSize: 15, color: colors.onSurfaceVariant),
          ),
          SizedBox(
            height: 64,
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 0,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: _Needle(colors.onSurface),
                trackShape: _Grooves(colors.outlineVariant),
              ),
              child: Slider(
                value: _value,
                semanticFormatterCallback: (_) => _words,
                onChanged: widget.enabled
                    ? (value) => setState(() => _value = value)
                    : null,
                onChangeEnd: (value) {
                  library.setAdventure(value);
                  widget.onChanged();
                },
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final end in ['Familiar', 'Surprising'])
                Text(
                  end,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Grooves that get wider apart, and gold up to the needle.
class _Grooves extends SliderTrackShape {
  final Color color;

  const _Grooves(this.color);

  static const _count = 41;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(
    offset.dx + 2,
    offset.dy,
    parentBox.size.width - 4,
    parentBox.size.height,
  );

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    );
    for (var i = 0; i < _count; i++) {
      final at = i / (_count - 1), x = rect.left + rect.width * at;
      final half = 7 + 9 * at;
      context.canvas.drawLine(
        Offset(x, rect.center.dy - half),
        Offset(x, rect.center.dy + half),
        Paint()
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..color = x <= thumbCenter.dx ? gold : color,
      );
    }
  }
}

class _Needle extends SliderComponentShape {
  final Color color;

  const _Needle(this.color);

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(8, 48);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) => context.canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 8, height: 48),
      const Radius.circular(4),
    ),
    Paint()..color = color,
  );
}
