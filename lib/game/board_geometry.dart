//  board_geometry.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart'
    show OrthographicCamera, OrthographicProjection, OrthographicSize;
import 'package:vector_math/vector_math.dart';

import '../models/block.dart';
import '../models/level.dart';

/// Frames a whole level once and projects the same coordinates used by its 3D nodes.
class BoardGeometry {
  BoardGeometry(Level level) {
    final direction = Vector3(-2.5, 16, -8.8);
    final forward = -direction.normalized();
    final right = Vector3(0, 1, 0).cross(forward).normalized();
    final up = forward.cross(right);
    var left = double.infinity;
    var rightEdge = -double.infinity;
    var bottom = double.infinity;
    var top = -double.infinity;

    for (final tile in level.tiles.values) {
      final position = tilePosition(tile);
      for (final x in [-tileWidth / 2, tileWidth / 2]) {
        for (final y in [0.0, tileHeight]) {
          for (final z in [-tileWidth / 2, tileWidth / 2]) {
            final point = position + Vector3(x, y, z);
            final horizontal = point.dot(right);
            final vertical = point.dot(up);
            left = math.min(left, horizontal);
            rightEdge = math.max(rightEdge, horizontal);
            bottom = math.min(bottom, vertical);
            top = math.max(top, vertical);
          }
        }
      }
    }
    final target = right * ((left + rightEdge) / 2) + up * ((bottom + top) / 2);
    camera = OrthographicCamera(
      position: target + direction,
      target: target,
      projection: OrthographicProjection(
        // Use the largest shipped board frame so sparse levels stay centered
        // without changing the apparent tile size.
        size: OrthographicSize.contain(_frameWidth, _frameHeight),
        far: 60,
      ),
    );
  }

  // Match the Blender export dimensions. Logical cells remain one unit square.
  static const tileWidth = .94;
  static const tileHeight = .24;
  static const layerHeight = .24;
  static const _frameWidth = 7.96;
  static const _frameHeight = 6.43;
  late final OrthographicCamera camera;

  // Rows increase down the board; the orthographic camera faces positive Z.
  static Vector3 tilePosition(Tile tile) =>
      Vector3(tile.x / 2, .006 + tile.layer * layerHeight, -tile.y / 2);

  Offset center(Tile tile, Size size) => camera.worldToScreen(
    tilePosition(tile) + Vector3(0, tileHeight, 0),
    size,
  )!;

  // The top center can be hidden by a neighboring tile in the camera view.
  // Project interior samples and ask the scene which solid is in front.
  Rect? visibleTarget(Tile tile, Size size, int? Function(Offset) hit) {
    final position = tilePosition(tile);
    final sizePx = math.min(
      44.0,
      size.width / camera.projection.size.visibleSize(size).x * tileWidth * .85,
    );
    for (final (x, z) in const [
      (0.0, 0.0),
      (-.21, 0.0),
      (.21, 0.0),
      (0.0, -.23),
      (0.0, .23),
      (-.24, -.24),
      (.24, -.24),
      (-.24, .24),
      (.24, .24),
      (-.36, 0.0),
      (.36, 0.0),
      (0.0, -.36),
      (0.0, .36),
      (-.34, -.34),
      (.34, -.34),
      (-.34, .34),
      (.34, .34),
    ]) {
      final point = camera.worldToScreen(
        position + Vector3(x, tileHeight, z),
        size,
      )!;
      if (hit(point) == tile.id) {
        return Rect.fromCenter(center: point, width: sizePx, height: sizePx);
      }
    }
    return null;
  }
}
