//  progress_test.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:convert';
import 'dart:io';

import 'package:flame_learn/game/progress.dart';
import 'package:flame_learn/game/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'level_content_test.dart' show readLevels;

void main() {
  test(
    'queued saves preserve unlocks, settings, the latest turn, and undo',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'stack-progress-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/progress.json');
      final store = ProgressStore(file);
      final levels = readLevels();
      final level = levels[1];
      final session = GameSession(level)..take(level.solution[0]);
      const settings = PlayerSettings(
        sound: false,
        language: GameLanguage.chinese,
        reduceMotion: true,
      );
      final first = store.save(PlayerProgress(completed: 1, session: session));
      session.take(level.solution[1]);
      final second = store.save(
        PlayerProgress(completed: 1, settings: settings, session: session),
      );
      await Future.wait([first, second]);
      final saved = await ProgressStore(file).load(levels);
      expect(saved.completed, 1);
      expect(saved.settings.language, GameLanguage.chinese);
      expect(saved.settings.sound, isFalse);
      expect(saved.settings.reduceMotion, isTrue);
      expect(saved.session!.toJson(), session.toJson());
      expect(await File('${file.path}.tmp').exists(), isFalse);
    },
  );

  test('an incompatible round preserves unlocks and user settings', () async {
    final directory = await Directory.systemTemp.createTemp(
      'stack-progress-test',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/progress.json');
    await file.writeAsString(
      jsonEncode({
        'version': 2,
        'completed': 5,
        'level': 6,
        'session': {
          'board': [923],
        },
        'settings': {'language': 'chinese'},
      }),
    );
    final saved = await ProgressStore(file).load(readLevels());
    expect(saved.completed, 5);
    expect(saved.settings.language, GameLanguage.chinese);
    expect(saved.session, isNull);
  });
}
