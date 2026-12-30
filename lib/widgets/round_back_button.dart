import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Stays readable on top of a photo.
class RoundButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onPressed;

  const RoundButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: IconButton(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: colors.surface.withValues(alpha: 0.7),
          fixedSize: const Size.square(44),
        ),
        onPressed: onPressed,
        icon: HugeIcon(icon: icon, color: colors.onSurface),
      ),
    );
  }
}

class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  @override
  Widget build(BuildContext context) => RoundButton(
    label: 'Back',
    icon: HugeIcons.strokeRoundedArrowLeft01,
    onPressed: () => Navigator.pop(context),
  );
}
