//  board_scene.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
import 'package:flutter_scene/scene.dart' as scene;
import 'package:vector_math/vector_math.dart';

import '../models/block.dart';
import '../models/level.dart';
import '../ui/tile_style.dart';
import 'board_geometry.dart';

/// All levels reuse the Blender mesh and three material states per symbol.
class BoardAssets {
  BoardAssets._(this._tiles);

  final Map<Block, (scene.Mesh, scene.Mesh, scene.Mesh)> _tiles;
  static Future<BoardAssets>? _shared;

  static Future<BoardAssets> load() =>
      _shared ??= _load().catchError((Object error, StackTrace stack) {
        _shared = null;
        Error.throwWithStackTrace(error, stack);
      });

  static Future<BoardAssets> _load() async {
    await scene.Scene.initializeStaticResources();
    final model = await scene.Node.fromGlbAsset(
      'assets/models/ceramic_tile.glb',
    );
    final mesh = model.children.single.mesh!;
    final body = mesh.primitives.single.geometry;

    final entries = await Future.wait(
      tileStyles.entries.map((entry) async {
        final texture = await _makeTexture(entry.value);
        scene.Mesh tile(Vector4 tint) => scene.Mesh(
          body,
          scene.PhysicallyBasedMaterial(baseColorTexture: texture)
            ..baseColorFactor = tint
            ..metallicFactor = 0
            ..roughnessFactor = .43,
        );
        return MapEntry(entry.key, (
          tile(Vector4(1, 1, 1, 1)),
          tile(Vector4(.38, .33, .47, 1)),
          tile(Vector4(1, 1, .58, 1)),
        ));
      }),
    );
    return BoardAssets._(Map.fromEntries(entries));
  }

  // The symbol is baked into the albedo texture and follows the mesh UVs.
  static Future<scene.Texture2D> _makeTexture(TileStyle style) async {
    const dimension = 128;
    const center = ui.Offset(dimension / 2, dimension / 2);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xfff6eddf), ui.BlendMode.src)
      ..drawCircle(center, 42, ui.Paint()..color = style.tint);
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(style.icon.codePoint),
        style: TextStyle(
          color: style.ink,
          fontFamily: style.icon.fontFamily,
          package: style.icon.fontPackage,
          fontSize: 62,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    glyph.paint(canvas, center - ui.Offset(glyph.width / 2, glyph.height / 2));
    glyph.dispose();
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(dimension, dimension);
      try {
        return await scene.Texture2D.fromImage(image, opaque: true);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

/// The scene owns rendering and picking. The session owns whether a hit is legal.
class BoardScene {
  BoardScene(this.level, this.assets) : geometry = BoardGeometry(level) {
    renderScene.add(
      scene.Node(
        mesh: scene.Mesh(
          scene.PlaneGeometry(width: 80, depth: 80),
          scene.PhysicallyBasedMaterial()
            ..baseColorFactor = Vector4(.042, .032, .077, 1)
            ..metallicFactor = 0
            ..roughnessFactor = 1,
        ),
      )..raycastable = false,
    );
    for (final tile in level.tiles.values) {
      final node = scene.Node(
        name: tile.id.toString(),
        mesh: assets._tiles[tile.type]!.$1,
      )..position = BoardGeometry.tilePosition(tile);
      _nodes[tile.id] = node;
      _ids[node] = tile.id;
      renderScene.add(node);
    }
  }

  final Level level;
  final BoardAssets assets;
  final BoardGeometry geometry;
  final _nodes = <int, scene.Node>{};
  final _ids = <scene.Node, int>{};
  final renderScene = scene.Scene()
    ..environmentIntensity = .6
    ..directionalLight = scene.DirectionalLight(
      direction: Vector3(.55, -1, .42),
      intensity: 2,
      castsShadow: true,
      shadowCascadeCount: 1,
      shadowMaxDistance: 34,
      shadowAmbientStrength: .24,
      shadowDepthBias: .007,
      shadowNormalBias: .02,
    );

  void show(Set<int> board, Set<int> exposed, Set<int> highlighted) {
    for (final tile in level.tiles.values) {
      final node = _nodes[tile.id]!;
      final (active, covered, highlight) = assets._tiles[tile.type]!;
      node.visible = board.contains(tile.id);
      if (node.visible) {
        node.mesh = exposed.contains(tile.id)
            ? (highlighted.contains(tile.id) ? highlight : active)
            : covered;
      }
    }
  }

  int? hit(ui.Offset point, ui.Size size) {
    final hit = renderScene.raycast(
      geometry.camera.screenPointToRay(point, size),
    );
    return _ids[hit?.node];
  }

  ui.Rect? visibleTarget(Tile tile, ui.Size size) =>
      geometry.visibleTarget(tile, size, (point) => hit(point, size));

  void dispose() => renderScene.dispose();
}
