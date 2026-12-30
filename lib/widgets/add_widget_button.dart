import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../home_widgets.dart';
import '../theme.dart';

/// Puts one of the Android widgets on the home screen, which few people find
/// by themselves.
class AddWidgetButton extends StatelessWidget {
  const AddWidgetButton({super.key});

  Future<void> _choose(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final widget = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _Choice(),
    );
    if (widget == null || await HomeWidgets.add(widget)) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Your home screen won’t let apps add widgets. Hold an empty spot on '
          'it, then choose Widgets.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return OutlinedButton.icon(
      onPressed: () => _choose(context),
      style: OutlinedButton.styleFrom(foregroundColor: color),
      icon: HugeIcon(
        icon: HugeIcons.strokeRoundedDashboardSquareAdd,
        color: color,
        size: 22,
      ),
      label: const Text('Add a home screen widget'),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Semantics(
              header: true,
              child: Text('Which widget?', style: display(24)),
            ),
          ),
          for (final (id, icon, title, about) in const [
            (
              'playing',
              HugeIcons.strokeRoundedMusicNote03,
              'Now playing',
              'The song or episode that’s on, with a play button',
            ),
            (
              'bet',
              HugeIcons.strokeRoundedStar,
              'Today’s bet',
              'The one song a day the app is surest you’ll love',
            ),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 6,
              ),
              onTap: () => Navigator.pop(context, id),
              leading: HugeIcon(
                icon: icon,
                color: Theme.of(context).colorScheme.onSurface,
                size: 28,
              ),
              title: Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(about, style: const TextStyle(fontSize: 14)),
            ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}
