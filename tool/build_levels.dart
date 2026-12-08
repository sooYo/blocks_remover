//  build_levels.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

// Builds fixed boards and rejects any board that fails its legal move replay.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flame_learn/game/session.dart';
import 'package:flame_learn/models/block.dart';
import 'package:flame_learn/models/level.dart';

const _shapes = [
  BoardShape.square,
  BoardShape.diamond,
  BoardShape.heart,
  BoardShape.square,
  BoardShape.cross,
  BoardShape.heart,
  BoardShape.ring,
  BoardShape.steps,
  BoardShape.square,
  BoardShape.diamond,
  BoardShape.heart,
  BoardShape.cross,
  BoardShape.steps,
  BoardShape.ring,
  BoardShape.diamond,
  BoardShape.heart,
  BoardShape.square,
  BoardShape.heart,
];

List<String> _mask(BoardShape shape, int id) => switch (shape) {
  BoardShape.square when id <= 4 => ['###', '###', '###'],
  BoardShape.square when id <= 9 => ['####', '####', '####', '####'],
  BoardShape.square => ['#####', '#####', '#####', '#####', '#####'],
  BoardShape.heart => ['.#.#.', '#####', '#####', '.###.', '..#..'],
  BoardShape.diamond when id <= 6 => [
    '..#..',
    '.###.',
    '#####',
    '.###.',
    '..#..',
  ],
  BoardShape.diamond => ['..#..', '.###.', '#####', '#####', '.###.', '..#..'],
  BoardShape.cross => ['.###.', '.###.', '#####', '.###.', '.###.'],
  BoardShape.ring => ['.###.', '##.##', '#...#', '##.##', '.###.'],
  BoardShape.steps => ['##...', '###..', '####.', '.####', '..###', '...##'],
};

Level _buildLevel(int id) {
  final random = Random(7919 + id * 1129);
  final count = 9 + id * 3;
  final shape = _shapes[id - 1];
  final mask = _mask(shape, id);
  final tileTypes = Block.values.toList()..shuffle(random);
  final types = min(count ~/ 3, 3 + id ~/ 2);

  final cells = <(int, int)>[
    for (var y = 0; y < mask.length; y++)
      for (var x = 0; x < mask[y].length; x++)
        if (mask[y][x] == '#') (x * 2, y * 2),
  ];
  final positions = [for (final (x, y) in cells) (x, y, 0)];
  final depths = {for (final cell in cells) cell: 1};
  final height = id <= 2 ? 2 : (id <= 6 ? 3 : (id <= 12 ? 4 : 5));

  while (positions.length < count) {
    final available = cells.where((cell) => depths[cell]! < height).toList();
    final cell = available[random.nextInt(available.length)];
    final (x, y) = cell;
    final layer = depths[cell]!;
    final stagger = id >= 4 && layer.isOdd ? 1 : 0;
    positions.add((x + stagger, y, layer));
    depths[cell] = layer + 1;
  }

  final blank = [
    for (final (index, position) in positions.indexed)
      Tile(index, Block.bull, position.$1, position.$2, position.$3),
  ];
  final layout = Level(id: id, shape: shape, tiles: blank, solution: []);
  final remaining = blank.map((tile) => tile.id).toSet();
  final order = <int>[];
  final initial = remaining
      .where((id) => layout.blockers[id]!.isEmpty)
      .toList();
  while (remaining.isNotEmpty) {
    final exposed =
        (id == 1 && order.length < 3
                ? initial.where(remaining.contains)
                : remaining.where(
                    (id) => !layout.blockers[id]!.any(remaining.contains),
                  ))
            .toList();
    final next = exposed[random.nextInt(exposed.length)];
    order.add(next);
    remaining.remove(next);
  }

  final labels = <Block>[];
  var group = 0;
  final packSize = id <= 6 ? 1 : (id <= 12 ? 2 : 3);
  while (group < count ~/ 3) {
    final size = min(packSize, count ~/ 3 - group);
    final pack = [
      for (var i = 0; i < size; i++) tileTypes[(group + i) % types],
    ];
    labels.addAll(pack.take(size - 1));
    labels.addAll(List.filled(3, pack.last));
    for (final type in pack.take(size - 1).toList().reversed) {
      labels.addAll([type, type]);
    }
    group += size;
  }

  final tiles = blank.toList();
  for (final (index, tileId) in order.indexed) {
    final tile = blank[tileId];
    tiles[tileId] = Tile(tileId, labels[index], tile.x, tile.y, tile.layer);
  }
  final level = Level(id: id, shape: shape, tiles: tiles, solution: order);
  final session = GameSession(level);
  for (final tile in order) {
    if (session.take(tile) == null || session.needsRescue) {
      throw StateError('Level $id has an invalid solution at tile $tile.');
    }
  }
  if (session.phase != GamePhase.won) {
    throw StateError('Level $id does not clear.');
  }
  return level;
}

void main() {
  final levels = [for (var id = 1; id <= 18; id++) _buildLevel(id).toJson()];
  File('assets/levels/boards.json')
      .writeAsStringSync('[\n${levels.map(jsonEncode).join(',\n')}\n]\n');
}
