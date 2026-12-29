import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../api.dart' as api;
import '../constants.dart';
import '../theme.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/loader.dart';
import '../widgets/message.dart';
import '../widgets/skeleton.dart';
import '../widgets/song_tile.dart';
import 'collection_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text('Search', style: display(30)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SearchField(
              hint: 'Artists or songs',
              onChanged: (query) => setState(() => _query = query),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _query.isEmpty ? const _Genres() : _Results(_query)),
        ],
      ),
    ),
  );
}

/// Reports the text once the user stops typing.
class SearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const SearchField({super.key, required this.hint, required this.onChanged});

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _text = TextEditingController();
  Timer? _pause;

  void _changed(String text) {
    _pause?.cancel();
    _pause = Timer(
      Duration(milliseconds: text.isEmpty ? 0 : 350),
      () => widget.onChanged(text.trim()),
    );
    setState(() {});
  }

  @override
  void dispose() {
    _pause?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return TextField(
      controller: _text,
      onChanged: _changed,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: Padding(
          padding: const EdgeInsets.all(13),
          child: HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            color: color,
            size: 22,
          ),
        ),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                onPressed: () {
                  _text.clear();
                  _changed('');
                },
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedCancel01,
                  color: color,
                  size: 20,
                ),
              ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  final String query;

  const _Results(this.query);

  @override
  Widget build(BuildContext context) => Loader(
    key: ValueKey(query),
    load: () => api.search(query),
    skeleton: const Skeleton.results(),
    builder: (data, _) {
      if (data.artists.isEmpty && data.songs.isEmpty) {
        return Message(
          icon: 'zoom',
          title: 'No match for “$query”',
          text: 'Check the spelling, or try the artist’s name.',
        );
      }
      return CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (data.artists.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: ArtistRow(data.artists),
              ),
            ),
          SliverList.builder(
            itemCount: data.songs.length,
            itemBuilder: (_, i) => SongTile(data.songs, i),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      );
    },
  );
}

class _Genres extends StatelessWidget {
  const _Genres();

  @override
  Widget build(BuildContext context) => GridView.builder(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 240,
      // The name stays clear of the icon at larger text sizes.
      mainAxisExtent: 50 + MediaQuery.textScalerOf(context).scale(54),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    ),
    itemCount: genres.length,
    itemBuilder: (context, i) {
      final genre = genres[i];
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CollectionPage(
                title: genre.label,
                load: () => api.genre(genre.id),
              ),
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -14,
                bottom: -14,
                child: Image.asset(
                  'assets/icons3d/${genre.icon}.png',
                  width: 92,
                  excludeFromSemantics: true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(genre.label, style: display(17)),
              ),
            ],
          ),
        ),
      );
    },
  );
}
