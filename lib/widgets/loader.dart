import 'package:flutter/material.dart';

import 'message.dart';

/// Loads once, and again for a new key, after a failure or on [reload].
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(T data, Future<void> Function() reload) builder;

  /// Shown while loading: the shape of the page to come.
  final Widget skeleton;

  const Loader({
    super.key,
    required this.load,
    required this.builder,
    required this.skeleton,
  });

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _data = widget.load();

  Future<void> _reload() async {
    setState(() {
      _data = widget.load();
    });
    try {
      await _data;
    } on Exception {
      // The builder below shows it.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return widget.builder(snapshot.requireData, _reload);
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return widget.skeleton;
      }
      return Message(
        icon: 'wifi',
        title: 'Can’t reach the music',
        text: 'Check your connection, then try again.',
        action: 'Try again',
        onAction: _reload,
      );
    },
  );
}
