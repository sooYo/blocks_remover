//  block.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

/// Tile identities are shared by level data, saved games, and the UI.
enum Block {
  bull,
  chair,
  donut,
  ghost,
  hamburger,
  kettle,
  medicineKit,
  motorcycle,
  pliers,
  rooster,
  shovel,
  spanner,
  vehicle,
}

class Tile {
  const Tile(this.id, this.type, this.x, this.y, this.layer);

  factory Tile.fromJson(List<dynamic> json) => Tile(
    json[0] as int,
    Block.values.byName(json[1] as String),
    json[2] as int,
    json[3] as int,
    json[4] as int,
  );

  final int id;
  final Block type;

  /// Coordinates use half-tile units, so a tile spans two units on both axes.
  final int x;
  final int y;
  final int layer;

  bool overlaps(Tile other) =>
      (x - other.x).abs() < 2 && (y - other.y).abs() < 2;

  List<Object> toJson() => [id, type.name, x, y, layer];
}
