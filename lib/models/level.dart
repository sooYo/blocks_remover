//  level.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'block.dart';

enum BoardShape { square, heart, diamond, ring, cross, steps }

/// A fixed layout and the move sequence used to verify it before shipping.
class Level {
  Level({
    required this.id,
    required this.shape,
    required List<Tile> tiles,
    required List<int> solution,
  }) : tiles = Map.unmodifiable({for (final tile in tiles) tile.id: tile}),
       solution = List.unmodifiable(solution),
       blockers = Map.unmodifiable({
         for (final tile in tiles)
           tile.id: Set<int>.unmodifiable(
             tiles
                 .where(
                   (other) => other.layer > tile.layer && tile.overlaps(other),
                 )
                 .map((other) => other.id),
           ),
       });

  factory Level.fromJson(Map<String, dynamic> json) => Level(
    id: json['id'] as int,
    shape: BoardShape.values.byName(json['shape'] as String),
    tiles: (json['tiles'] as List<dynamic>)
        .map((tile) => Tile.fromJson(tile as List<dynamic>))
        .toList(),
    solution: (json['solution'] as List<dynamic>).cast<int>(),
  );

  final int id;
  final BoardShape shape;
  final Map<int, Tile> tiles;
  final List<int> solution;
  final Map<int, Set<int>> blockers;

  int get chapter => (id - 1) ~/ 6;

  Map<String, Object> toJson() => {
    'id': id,
    'shape': shape.name,
    'tiles': tiles.values.map((tile) => tile.toJson()).toList(),
    'solution': solution,
  };
}
