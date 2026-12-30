import 'dart:ui';

import 'package:flutter/material.dart';

/// A cover or a photo; a plain square while it loads or when it cannot.
class Artwork extends StatelessWidget {
  final String url;
  final double? size;
  final double radius;

  const Artwork(this.url, {super.key, this.size, this.radius = 8});

  /// What an [Artwork] of this [size] shows.
  static String address(String url, double? size) => size != null && size <= 80
      ? url
            .replaceFirst('500x500', '250x250')
            .replaceFirst('600x600', '250x250')
      : url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: url.isEmpty
            ? null
            : Image.network(
                address(url, size),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox(),
                frameBuilder: (_, child, frame, immediate) => immediate
                    ? child
                    : AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 250),
                        child: child,
                      ),
              ),
      ),
    );
  }
}

/// The cover, blurred, fading into the page. Put only `onSurface` text on it:
/// covers can be any colour.
class Backdrop extends StatelessWidget {
  final String url;
  final double end;

  const Backdrop(this.url, {super.key, this.end = 1});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return RepaintBoundary(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              surface.withValues(alpha: 0.7),
              surface.withValues(alpha: end),
            ],
          ),
        ),
        // The image stops short of the edge, or it shows there as a thin line.
        child: Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 48,
                sigmaY: 48,
                tileMode: TileMode.clamp,
              ),
              child: Artwork(url, radius: 0),
            ),
          ),
        ),
      ),
    );
  }
}
