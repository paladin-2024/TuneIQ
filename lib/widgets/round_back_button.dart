import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Stays readable on top of a photo.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: IconButton(
        tooltip: 'Back',
        style: IconButton.styleFrom(
          backgroundColor: colors.surface.withValues(alpha: 0.7),
          fixedSize: const Size.square(44),
        ),
        onPressed: () => Navigator.pop(context),
        icon: HugeIcon(
          icon: HugeIcons.strokeRoundedArrowLeft01,
          color: colors.onSurface,
        ),
      ),
    );
  }
}
