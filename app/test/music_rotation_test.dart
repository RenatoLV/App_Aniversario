import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/game_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameAudio> launch() async {
    final audio = GameAudio();
    await audio.initialize(await SharedPreferences.getInstance());
    return audio;
  }

  // The song was drawn at random on every launch, so it could repeat, and each
  // game kept the same one until it ended.
  test('Opening the app never repeats the song of last time', () async {
    SharedPreferences.setMockInitialValues({});
    final songs = <String>[];
    for (var i = 0; i < 10; i++) {
      songs.add((await launch()).song!);
    }
    expect(songs.take(5).toSet().length, 5);
    for (var i = 1; i < songs.length; i++) {
      expect(songs[i], isNot(songs[i - 1]));
    }
  });

  test('Every visit to a game and every return changes the song', () async {
    SharedPreferences.setMockInitialValues({});
    final audio = await launch();
    final inBlocks = <String>[], heard = [audio.song!];
    for (var i = 0; i < 8; i++) {
      audio.enter('blocks');
      inBlocks.add(audio.song!);
      heard.add(audio.song!);
      // Space shares songs with the block game.
      audio.enter('space');
      heard.add(audio.song!);
      audio.enter('menu');
      heard.add(audio.song!);
    }
    expect(inBlocks.toSet().length, 4);
    for (var i = 1; i < heard.length; i++) {
      expect(heard[i], isNot(heard[i - 1]));
    }
    final song = audio.song;
    audio.enter('menu'); // Same place: the song goes on.
    expect(audio.song, song);
  });

  test('Every scene has more than one bundled song', () {
    final manifest =
        jsonDecode(File('assets/audio/music/tracks.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final entry in manifest.entries) {
      final songs = (entry.value as List).cast<String>();
      expect(songs.toSet().length, greaterThan(1), reason: entry.key);
      for (final song in songs) {
        expect(File('assets/audio/music/$song').existsSync(), isTrue);
      }
    }
  });
}
