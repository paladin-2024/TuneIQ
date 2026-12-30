import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';

/// Such as "1 h 5 min"; never "0 min".
String spokenLength(Duration length) {
  final minutes = max(1, (length.inSeconds / 60).ceil());
  return minutes < 60
      ? '$minutes min'
      : minutes % 60 == 0
      ? '${minutes ~/ 60} h'
      : '${minutes ~/ 60} h ${minutes % 60} min';
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Today", "Yesterday", "3 May", or "3 May 2024" for another year.
String spokenDate(DateTime date, DateTime now) {
  final day = date.toLocal();
  final ago = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (ago == 0) return 'Today';
  if (ago == 1) return 'Yesterday';
  final year = day.year == now.year ? '' : ' ${day.year}';
  return '${day.day} ${_months[day.month - 1]}$year';
}

/// How much of a started episode is left, or how long it is.
String episodeTime(Episode episode) {
  final at = library.placeIn(episode);
  if (episode.length == Duration.zero) return at == null ? '' : 'Started';
  return at == null || at >= episode.length
      ? spokenLength(episode.length)
      : '${spokenLength(episode.length - at)} left';
}

/// Tapping plays the episode from where the user stopped.
class EpisodeTile extends StatelessWidget {
  final Episode episode;

  const EpisodeTile(this.episode, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([player, library]),
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final current = player.song?.id == episode.id;
      final at = library.placeIn(episode);
      final quiet = TextStyle(
        fontSize: 14,
        height: 1.4,
        color: colors.onSurfaceVariant,
      );
      return Semantics(
        button: true,
        selected: current,
        child: InkWell(
          onTap: () => current ? player.toggle() : player.play([episode]),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        episode.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: current ? colors.tertiary : colors.onSurface,
                        ),
                      ),
                      if (episode.about.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          episode.about.replaceAll(RegExp(r'\s+'), ' '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: quiet,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (episode.date case final date?)
                            spokenDate(date, DateTime.now()),
                          if (episodeTime(episode) case final time
                              when time.isNotEmpty)
                            time,
                        ].join(', '),
                        style: quiet.copyWith(fontSize: 13),
                      ),
                      if (at != null && episode.length > Duration.zero) ...[
                        const SizedBox(height: 8),
                        EpisodeProgress(episode, at),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: current ? gold : colors.surfaceContainerHigh,
                  ),
                  alignment: Alignment.center,
                  child: HugeIcon(
                    icon: current && player.playing ? pauseIcon : playIcon,
                    color: current ? const Color(0xFF1C1D20) : colors.onSurface,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class EpisodeProgress extends StatelessWidget {
  final Episode episode;
  final Duration at;

  const EpisodeProgress(this.episode, this.at, {super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LinearProgressIndicator(
      minHeight: 4,
      borderRadius: BorderRadius.circular(2),
      color: gold,
      backgroundColor: Theme.of(context).colorScheme.outlineVariant,
      value: (at.inSeconds / episode.length.inSeconds).clamp(0, 1),
    ),
  );
}
