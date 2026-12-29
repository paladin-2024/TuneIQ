import 'package:flutter_test/flutter_test.dart';
import 'package:music_recommendation_system_frontend/blend_code.dart';
import 'package:music_recommendation_system_frontend/models.dart';

Vote vote(int id, double value, [String? name]) =>
    Vote(songId: id, artistId: id, artist: name ?? 'Artist $id', value: value);

void main() {
  test('a code brings the artists over, and only the clear opinions', () {
    final read = readBlendCode(
      ' ${blendCode([vote(1, 1, 'Beyoncé'), vote(2, -1), vote(3, -0.3)])}\n',
    )!;
    expect(read.map((v) => (v.artistId, v.artist, v.value)), [
      (1, 'Beyoncé', 1.0),
      (2, 'Artist 2', -1.0),
    ]);
  });

  test('stays small enough to scan', () {
    final code = blendCode([
      for (var i = 0; i < 300; i++) vote(100000000 + i, i % 3 == 0 ? -1 : 1),
    ]);
    expect(readBlendCode(code), hasLength(9));
    expect(code.length, lessThan(400));
  });

  test('refuses anything else', () {
    for (final text in [
      '',
      'https://example.com',
      'tuneiq1:',
      'tuneiq1:{}',
      'tuneiq1:[1]',
      'tuneiq1:[["x","y",1]]',
      'tuneiq1:[[1,"y"]]',
      'tuneiq1:[[1,"y",-1]]',
      'tuneiq1:[${List.filled(10, '[1,"y",1]').join(',')}]',
    ]) {
      expect(readBlendCode(text), isNull, reason: text);
    }
  });
}
