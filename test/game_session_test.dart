//  game_session_test.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'package:flame_learn/game/session.dart';
import 'package:flame_learn/models/block.dart';
import 'package:flame_learn/models/level.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all higher overlaps block a tile and a touching edge does not', () {
    final session = GameSession(
      Level(
        id: 1,
        shape: BoardShape.square,
        tiles: const [
          Tile(0, Block.bull, 0, 0, 0),
          Tile(1, Block.bull, 1, 1, 1),
          Tile(2, Block.bull, 0, 0, 3),
          Tile(3, Block.chair, 2, 0, 0),
        ],
        solution: [],
      ),
    );
    expect(session.take(0), isNull);
    expect(session.take(1), isNull);
    expect(session.isExposed(3), isFalse);
    expect(session.take(2)!.unlocked, {1});
    expect(session.isExposed(0), isFalse);
    expect(session.take(1)!.unlocked, {0, 3});
    expect(session.isExposed(3), isTrue);
    expect(session.take(0)!.matched.map((tile) => tile.id), [2, 1, 0]);
  });

  test(
    'matches stay contiguous and the seventh slot settles before rescue',
    () {
      const a = Block.bull;
      const b = Block.chair;
      const c = Block.donut;
      final separated = GameSession(_level([a, b, a, a, b, b]));
      for (final id in [0, 1, 2, 3]) {
        expect(separated.take(id)!.matched, isEmpty);
      }
      expect(separated.tray.map((tile) => tile.type), [a, b, a, a]);

      final session = GameSession(_level([a, b, c, a, b, b, b, c, c]));
      for (var id = 0; id < 6; id++) {
        expect(session.take(id), isNotNull);
      }
      expect(session.take(6)!.matched.map((tile) => tile.id), [4, 5, 6]);
      expect(session.tray.map((tile) => tile.type), [a, b, c, a]);
      expect(session.phase, GamePhase.playing);
      expect(session.take(6), isNull);
    },
  );

  test('undo and clear are single-use, and a restart restores both', () {
    const a = Block.bull;
    const b = Block.chair;
    const c = Block.donut;
    final level = _level([a, b, c, a, b, c, a, b, c]);
    final session = GameSession(level);
    for (var id = 0; id < 7; id++) {
      session.take(id);
    }
    expect(session.phase, GamePhase.rescue);
    expect(session.take(7), isNull);
    expect(session.undo(), isTrue);
    expect(session.hasUndo, isFalse);
    expect(session.tray.map((tile) => tile.id), [0, 1, 2, 3, 4, 5]);
    session.take(6);
    expect(session.clearTray(), isTrue);
    expect(session.tray, isEmpty);
    expect(
      session.board.map((tile) => tile.id),
      unorderedEquals(level.tiles.keys),
    );
    expect(session.hasClear, isFalse);
    for (var id = 0; id < 7; id++) {
      session.take(id);
    }
    expect(session.phase, GamePhase.lost);
    expect(session.undo(), isFalse);
    expect(session.clearTray(), isFalse);
    final restarted = GameSession(level);
    expect(restarted.phase, GamePhase.playing);
    expect(restarted.hasUndo, isTrue);
    expect(restarted.hasClear, isTrue);
  });

  test('an empty board with a partially full tray enters rescue, preserving matches', () {
    const a = Block.bull;
    const b = Block.chair;
    const c = Block.donut;
    final session = GameSession(_level([c, c, c, a, b, a, b, a, b]));
    for (var id = 0; id < 9; id++) {
      session.take(id);
    }
    expect(session.board, isEmpty);
    expect(session.tray.length, 6);
    expect(session.phase, GamePhase.rescue);
    expect(session.clearTray(), isTrue);
    expect(session.board.map((tile) => tile.id), [3, 4, 5, 6, 7, 8]);
    for (final id in [3, 5, 7, 4, 6, 8]) {
      expect(session.take(id), isNotNull);
    }
    expect(session.phase, GamePhase.won);
  });

  test(
    'undo restores a match when the last move both matches and enters rescue',
    () {
      const a = Block.bull;
      const b = Block.chair;
      final session = GameSession(_level([a, b, b, b]));
      for (var id = 0; id < 4; id++) {
        session.take(id);
      }
      expect(session.phase, GamePhase.rescue);
      final reloaded = GameSession.restore(session.level, session.toJson());
      expect(reloaded.undo(), isTrue);
      expect(reloaded.tray.map((tile) => tile.id), [0, 1, 2]);
      expect(reloaded.board.single.id, 3);
    },
  );
}

Level _level(List<Block> types) => Level(
  id: 1,
  shape: BoardShape.square,
  tiles: [
    for (final (index, type) in types.indexed)
      Tile(index, type, index * 2, 0, 0),
  ],
  solution: [],
);
