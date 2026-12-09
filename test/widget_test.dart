//  widget_test.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:io';

import 'package:flame_learn/game/progress.dart';
import 'package:flame_learn/game/session.dart';
import 'package:flame_learn/main.dart';
import 'package:flame_learn/models/block.dart';
import 'package:flame_learn/models/level.dart';
import 'package:flame_learn/ui/board_view.dart';
import 'package:flame_learn/ui/tile_style.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'level_content_test.dart' show readLevels;

void main() {
  testWidgets('opens the tutorial and tray on a compact phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('stack-match-test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final levels = readLevels();
    final store = _MemoryStore(File('${directory.path}/progress.json'));
    await tester.pumpWidget(
      MyApp(
        levels: levels,
        store: store,
        progress: const PlayerProgress(
          settings: PlayerSettings(sound: false, haptics: false),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Stack & Match'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Match three in a row'), findsOneWidget);
    expect(find.text('0 / 7'), findsOneWidget);
    expect(tester.getSize(find.byType(BoardView)).width, lessThan(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('resumes a Chinese-language board on a landscape tablet', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1194, 834);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final levels = readLevels();
    final level = levels[2];
    final session = GameSession(level)..take(level.solution.first);
    await tester.pumpWidget(
      MyApp(
        levels: levels,
        store: _MemoryStore(File('unused.json')),
        progress: PlayerProgress(
          completed: 2,
          session: session,
          settings: const PlayerSettings(
            language: GameLanguage.chinese,
            sound: false,
            haptics: false,
            reduceMotion: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('继续游戏'));
    await tester.pump();
    expect(find.text('第 3 关'), findsOneWidget);
    expect(find.text('1 / 7'), findsOneWidget);
    expect(tester.getSize(find.byType(BoardView)).width, greaterThan(500));
    expect(tester.takeException(), isNull);
  });

  for (final interval in [40, 400]) {
    testWidgets(
      'keeps the first two tiles until the third lands ($interval ms)',
      (tester) async {
        final level = Level(
          id: 1,
          shape: BoardShape.square,
          tiles: const [
            Tile(0, Block.bull, 0, 0, 0),
            Tile(1, Block.bull, 2, 0, 0),
            Tile(2, Block.bull, 4, 0, 0),
            Tile(3, Block.chair, 6, 0, 0),
          ],
          solution: const [],
        );
        final session = GameSession(level);
        await tester.pumpWidget(
          MyApp(
            levels: [level, ...readLevels().skip(1)],
            store: _MemoryStore(File('unused.json')),
            progress: PlayerProgress(
              session: session,
              settings: const PlayerSettings(sound: false, haptics: false),
            ),
          ),
        );
        await tester.tap(find.text('Continue'));
        await tester.pump();

        final board = find.byType(BoardView);
        final tilesInTray = find.descendant(
          of: find.byType(AspectRatio),
          matching: find.byType(TileToken),
        );
        for (var id = 0; id < 3; id++) {
          tester.widget<BoardView>(board).onPick!(id, tester.getCenter(board));
          await tester.pump();
          if (id < 2) await tester.pump(Duration(milliseconds: interval));
        }

        expect(session.tray, isEmpty);
        expect(tilesInTray, findsNWidgets(interval == 40 ? 0 : 2));
        await tester.pump(const Duration(milliseconds: 360));
        expect(tilesInTray, findsNWidgets(2));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tilesInTray, findsNWidgets(3));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tilesInTray, findsNothing);
      },
    );
  }
}

class _MemoryStore extends ProgressStore {
  _MemoryStore(super.file);

  @override
  Future<void> save(PlayerProgress progress) async {}
}
