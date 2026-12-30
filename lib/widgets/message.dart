import 'package:flutter/material.dart';

import '../theme.dart';

/// Fills a page that has nothing to list.
class Message extends StatelessWidget {
  final String icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  const Message({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Image.asset(
            'assets/icons3d/$icon.png',
            width: 136,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center, style: display(22)),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 24),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}
