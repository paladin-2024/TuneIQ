import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../constants.dart';
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets/artwork.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/message.dart';
import '../widgets/record_cover.dart';
import '../widgets/skeleton.dart';

/// The first thing a new user does: genres, then clips to love or not. Each
/// answer decides the next clip. The playlists come from it.
class TastePage extends StatefulWidget {
  const TastePage({super.key});

  /// Clips to judge; more only while the user loved none.
  static const clips = 10;

  @override
  State<TastePage> createState() => _TastePageState();
}

class _TastePageState extends State<TastePage> {
  final _genres = {...library.genres};
  final _answers = <Vote>[];
  bool _listening = false;
  Song? _song;
  bool _failed = false;
  Map<double, Future<Song?>> _ready = {};

  /// Made for either answer to the last clip.
  final _playlists = <double, Playlists>{};

  int get _judged => _answers.where((v) => v.value != 0).length;
  bool get _loved => _answers.any((v) => v.value > 0);

  /// The first clip, ready while the user still looks at the genres.
  Future<Song?>? _first;
  Timer? _choosing;

  @override
  void dispose() {
    _choosing?.cancel();
    super.dispose();
  }

  void _toggle(String genre) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_genres.remove(genre)) _genres.add(genre);
    });
    _first = null;
    _choosing?.cancel();
    if (_genres.isEmpty) return;
    _choosing = Timer(
      const Duration(milliseconds: 700),
      () => _first = _soon([])..ignore(),
    );
  }

  void _start() {
    _choosing?.cancel();
    _next(_first);
    _first = null;
  }

  Future<Song?> _ask(List<Vote> answers) =>
      api.nextQuestion([..._genres], answers);

  /// Asks, and gets the clip and its cover too.
  Future<Song?> _soon(List<Vote> answers) async {
    final song = await _ask(answers);
    if (song != null && mounted) {
      player.prepare(song);
      precacheImage(pictureAt(song.cover), context, onError: (_, _) {});
    }
    return song;
  }

  bool _isLast(double value) =>
      _judged + 1 >= TastePage.clips && (_loved || value > 0);

  /// Gets what follows either answer while this clip plays. After the last one
  /// that is the playlists: the backend makes them faster the second time.
  void _prepare(Song song) {
    _ready = {
      for (final value in [Vote.love, Vote.no])
        if (!_isLast(value))
          value: _soon([..._answers, Vote.song(song, value)])..ignore(),
    };
    _preparePlaylists(song);
  }

  /// One after the other: Deezer only takes so many requests at a time.
  Future<void> _preparePlaylists(Song song) async {
    for (final value in [Vote.love, Vote.no]) {
      if (!_isLast(value) || _song != song) return;
      try {
        final made = await api.playlists(
          [...library.taste, ..._answers, Vote.song(song, value)],
          library.adventure,
          library.recentSongs,
        );
        if (!mounted || _song != song) return;
        _playlists[value] = made;
        for (final cover in _firstCovers(made)) {
          precacheImage(pictureAt(cover), context, onError: (_, _) {});
        }
      } on Exception {
        // Home asks again.
      }
    }
  }

  /// What Home shows before the user scrolls.
  static Set<String> _firstCovers(Playlists lists) => {
    for (final songs in lists.values)
      if (songs.isNotEmpty) songs.first.cover,
    for (final song in (lists['your_sound'] ?? <Song>[]).take(5))
      Artwork.address(song.cover, 50),
  };

  Future<void> _next([Future<Song?>? ready]) async {
    _playlists.clear();
    setState(() {
      _listening = true;
      _song = null;
      _failed = false;
    });
    try {
      final song = await (ready ?? _ask(_answers));
      if (!mounted) return;
      if (song == null) return _loved ? _finish() : _startOver();
      setState(() => _song = song);
      player.play([song]);
      _prepare(song);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _answer(double value) {
    final song = _song;
    if (song == null) return;
    HapticFeedback.lightImpact();
    _answers.add(Vote.song(song, value));
    if (_judged >= TastePage.clips && _loved) {
      _finish();
    } else {
      _next(_ready[value]);
    }
  }

  void _finish() {
    player.stop();
    if (Navigator.canPop(context)) Navigator.pop(context);
    // Later, Home keeps its playlists until the user updates them.
    final made = library.hasTaste ? null : _playlists[_answers.last.value];
    library.finishTaste([..._genres], _answers);
    if (made != null) library.keepPlaylists(made);
  }

  /// Every clip was heard and none was loved.
  void _startOver() {
    player.stop();
    setState(() {
      _answers.clear();
      _listening = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('None of those? Try another genre.')),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_listening,
    onPopInvokedWithResult: (popped, _) {
      if (popped) return;
      player.stop();
      setState(() => _listening = false);
    },
    child: Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _listening ? _listen(context) : _choose(context),
      ),
    ),
  );

  Widget _choose(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      key: const ValueKey('genres'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Text('What do you like?', style: display(33)),
                        Text(
                          'Choose your genres. Then you hear '
                          '${TastePage.clips} short clips, and your answers '
                          'make your playlists.',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  sliver: SliverGrid.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.5,
                    children: [
                      for (final genre in genres)
                        _GenreTile(
                          label: genre.label,
                          icon: genre.icon,
                          selected: _genres.contains(genre.id),
                          onTap: () => _toggle(genre.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _genres.isEmpty ? null : _start,
                child: Text(
                  _genres.isEmpty ? 'Choose at least one' : 'Play the clips',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _listen(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final song = _song;
    return Stack(
      key: const ValueKey('clips'),
      children: [
        if (song != null) Positioned.fill(child: Backdrop(song.cover)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Progress(_judged),
                Expanded(
                  child: _failed
                      ? Message(
                          icon: 'wifi',
                          title: 'Can’t reach the music',
                          text: 'Your answers are kept. Try again.',
                          action: 'Try again',
                          onAction: _next,
                        )
                      : song == null
                      ? const Skeleton.clip()
                      : _Clip(song, key: ValueKey(song.id), onAnswer: _answer),
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _AnswerButton(
                        label: 'Not for me',
                        icon: HugeIcons.strokeRoundedCancel01,
                        onPressed: song == null ? null : () => _answer(Vote.no),
                      ),
                    ),
                    Expanded(
                      child: _AnswerButton(
                        label: 'Love it',
                        icon: filled(HugeIcons.strokeRoundedFavourite),
                        background: gold,
                        onPressed: song == null
                            ? null
                            : () => _answer(Vote.love),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: song == null ? null : () => _answer(0),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.onSurface,
                      minimumSize: const Size(64, 48),
                    ),
                    child: const Text('Not sure, play another'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GenreTile extends StatelessWidget {
  final String label;
  final String icon;
  final bool selected;
  final VoidCallback onTap;

  const _GenreTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            width: 3,
            color: selected ? gold : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned(
                right: -8,
                bottom: -10,
                child: Image.asset(
                  'assets/icons3d/$icon.png',
                  width: 92,
                  excludeFromSemantics: true,
                ),
              ),
              Positioned(
                left: 16,
                top: 14,
                child: Text(label, style: display(18)),
              ),
              if (selected)
                const Positioned(right: 10, top: 10, child: PickedBadge()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final int judged;

  const _Progress(this.judged);

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          judged < TastePage.clips
              ? 'Clip ${judged + 1} of ${TastePage.clips}'
              : 'Until you love one',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        ExcludeSemantics(
          child: Row(
            spacing: 4,
            children: [
              for (var i = 0; i < TastePage.clips; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i < judged
                          ? gold
                          : onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The record follows the finger: right is love, left is not for me.
class _Clip extends StatefulWidget {
  final Song song;
  final void Function(double value) onAnswer;

  const _Clip(this.song, {super.key, required this.onAnswer});

  @override
  State<_Clip> createState() => _ClipState();
}

class _ClipState extends State<_Clip> {
  static const _far = 96.0;

  double _drag = 0;
  bool _held = false;

  void _release(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (_drag > _far || (_drag > 24 && speed > 700)) {
      widget.onAnswer(Vote.love);
    } else if (_drag < -_far || (_drag < -24 && speed < -700)) {
      widget.onAnswer(Vote.no);
    } else {
      setState(() {
        _held = false;
        _drag = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _held = true,
      onHorizontalDragUpdate: (d) =>
          setState(() => _drag += d.primaryDelta ?? 0),
      onHorizontalDragEnd: _release,
      onHorizontalDragCancel: () => setState(() {
        _held = false;
        _drag = 0;
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Center(
                child: AnimatedContainer(
                  duration: _held
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  transformAlignment: Alignment.bottomCenter,
                  transform: Matrix4.translationValues(_drag, 0, 0)
                    ..rotateZ(_drag / 1600),
                  child: RecordCover(
                    widget.song.cover,
                    size: (box.maxWidth / (1 + RecordCover.reach)).clamp(
                      0,
                      (box.maxHeight - 24).clamp(0, 400),
                    ),
                    playing: player.playing,
                  ),
                ),
              ),
            ),
          ),
          Text(
            widget.song.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: display(28),
          ),
          const SizedBox(height: 4),
          Text(
            player.failed
                ? '${widget.song.artist}. This clip won’t play.'
                : widget.song.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}

class _AnswerButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final Color? background;
  final VoidCallback? onPressed;

  const _AnswerButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = background == null
        ? colors.onSurface
        : const Color(0xFF1C1D20);
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background ?? colors.surfaceContainerHigh,
        foregroundColor: color,
        disabledBackgroundColor: colors.surfaceContainer,
        minimumSize: const Size(64, 60),
      ),
      icon: HugeIcon(
        icon: icon,
        color: onPressed == null ? colors.onSurfaceVariant : color,
        size: 22,
      ),
      label: Text(label),
    );
  }
}
