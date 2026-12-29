import 'package:flutter/material.dart';

/// The longest name of a mix, which Spotify takes too.
const _longest = 60;

/// Asks what to call a mix, with [suggestion] filled in. Null when the user
/// changes their mind.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String suggestion,
  required String action,
}) => showDialog(
  context: context,
  builder: (_) =>
      _NameDialog(title, '${suggestion.characters.take(_longest)}', action),
);

class _NameDialog extends StatefulWidget {
  final String title;
  final String suggestion;
  final String action;

  const _NameDialog(this.title, this.suggestion, this.action);

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  /// All selected, so typing replaces it.
  late final _name = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.suggestion,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.suggestion.length,
      ),
    ),
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: _longest,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _done(),
      decoration: const InputDecoration(labelText: 'Name'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ValueListenableBuilder(
        valueListenable: _name,
        builder: (_, value, _) => FilledButton(
          onPressed: value.text.trim().isEmpty ? null : _done,
          child: Text(widget.action),
        ),
      ),
    ],
  );
}
