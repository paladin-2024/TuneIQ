import 'dart:convert';

import 'models.dart';

/// A taste small enough for a QR code: only artists and what the user thinks of
/// them, never a name or an account.
const _start = 'tuneiq1:';
const _most = 9;

String blendCode(List<Vote> taste) {
  // The newest opinion on each artist, strongest first.
  final artists = {
    for (final vote in taste)
      if (vote.value.abs() == 1) vote.artistId: vote,
  };
  final loved = artists.values.where((v) => v.value > 0).toList().reversed;
  final not = artists.values.where((v) => v.value < 0).toList().reversed;
  final chosen = [...loved.take(_most - not.take(3).length), ...not.take(3)];
  return _start +
      jsonEncode([
        for (final v in chosen) [v.artistId, v.artist, v.value.toInt()],
      ]);
}

/// Null for anything but a code this app made: it comes from someone else.
List<Vote>? readBlendCode(String text) {
  text = text.trim();
  if (!text.startsWith(_start) || text.length > 4000) return null;
  try {
    final votes = [
      for (final [int id, String artist, int value]
          in (jsonDecode(text.substring(_start.length)) as List).cast<List>())
        Vote(artistId: id, artist: artist, value: value.sign.toDouble()),
    ];
    return votes.length <= _most && votes.any((v) => v.value > 0)
        ? votes
        : null;
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  } on StateError {
    return null;
  }
}
