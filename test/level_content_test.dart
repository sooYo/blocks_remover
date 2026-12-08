//  level_content_test.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flame_learn/game/board_geometry.dart';
import 'package:flame_learn/game/session.dart';
import 'package:flame_learn/models/block.dart';
import 'package:flame_learn/models/level.dart';
import 'package:flutter_test/flutter_test.dart';

List<Level> readLevels() =>
    (jsonDecode(File('assets/levels/boards.json').readAsStringSync())
            as List<dynamic>)
        .map((entry) => Level.fromJson(entry as Map<String, dynamic>))
        .toList();

void main() {
  test('the heart points down in the orthographic view', () {
    final level = readLevels().firstWhere(
      (level) => level.shape == BoardShape.heart,
    );
    final lobes = level.tiles.values.where(
      (tile) => tile.layer == 0 && tile.y == 0,
    );
    final tip = level.tiles.values.singleWhere(
      (tile) => tile.layer == 0 && tile.y == 8,
    );
    final geometry = BoardGeometry(level);
    const size = Size(288, 300);
    for (final lobe in lobes) {
      expect(
        geometry.center(lobe, size).dy,
        lessThan(geometry.center(tip, size).dy),
      );
    }
  });

  test('all 18 boards are framed and have a legal no-tool solution', () {
    final levels = readLevels();
    expect(levels.length, 18);
    expect(
      levels.map((level) => level.shape).toSet(),
      containsAll([BoardShape.heart, BoardShape.square]),
    );
    for (final (index, level) in levels.indexed) {
      final number = index + 1;
      expect(level.id, number);
      expect(level.tiles.length, 12 + index * 3);
      expect(level.solution.toSet(), level.tiles.keys.toSet());
      expect(level.solution.length, level.tiles.length);
      final counts = <Block, int>{};
      for (final tile in level.tiles.values) {
        counts.update(tile.type, (count) => count + 1, ifAbsent: () => 1);
        final sameLayer = level.tiles.values.where(
          (other) => other.layer == tile.layer && other.id != tile.id,
        );
        expect(
          sameLayer.any(tile.overlaps),
          isFalse,
          reason: 'Level $number, tile ${tile.id}',
        );
        if (tile.layer > 0) {
          expect(
            level.tiles.values.any(
              (other) => other.layer == tile.layer - 1 && tile.overlaps(other),
            ),
            isTrue,
            reason: 'Support for tile ${tile.id} of level $number',
          );
        }
      }
      expect(counts.values.every((count) => count % 3 == 0), isTrue);
      final geometry = BoardGeometry(level);
      for (final size in const [Size(288, 300), Size(740, 650)]) {
        for (final tile in level.tiles.values) {
          expect(
            (Offset.zero & size).contains(geometry.center(tile, size)),
            isTrue,
            reason: 'Level $number, tile ${tile.id}, viewport $size',
          );
        }
      }

      final session = GameSession(level);
      for (final id in level.solution) {
        expect(session.take(id), isNotNull, reason: 'Level $number, tile $id');
        expect(session.needsRescue, isFalse, reason: 'Level $number, tile $id');
      }
      expect(session.phase, GamePhase.won, reason: 'Level $number');
    }
  });
}
