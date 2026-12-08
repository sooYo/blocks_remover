//  board_view.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'package:flutter/semantics.dart';
import 'package:flutter_scene/scene.dart' show SceneView;
import 'package:material_ui/material_ui.dart';

import '../game/board_scene.dart';
import '../game/session.dart';
import '../models/level.dart';
import 'game_text.dart';
import 'palette.dart';

/// A Flutter viewport for the 3D board, with matching pointer and VoiceOver actions.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.level,
    this.session,
    this.onPick,
    this.highlighted = const {},
  });

  final Level level;
  final GameSession? session;
  final void Function(int, Offset)? onPick;
  final Set<int> highlighted;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  late var _assets = BoardAssets.load();
  BoardScene? _board;

  @override
  void didUpdateWidget(BoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level != widget.level) {
      _board?.dispose();
      _board = null;
    }
  }

  @override
  void dispose() {
    _board?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.surface,
    child: FutureBuilder(
      future: _assets,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _assets = BoardAssets.load()),
              child: Text(
                GameText.of(context).say('Reload 3D board', '重新加载 3D 棋盘'),
              ),
            ),
          );
        }
        final assets = snapshot.data;
        if (assets == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final boardScene = _board ??= BoardScene(widget.level, assets);
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            if (size.isEmpty) return const SizedBox.shrink();
            return _viewport(context, boardScene, size);
          },
        );
      },
    ),
  );

  Widget _viewport(BuildContext context, BoardScene boardScene, Size size) {
    final session = widget.session;
    final board =
        session?.board.map((tile) => tile.id).toSet() ??
        widget.level.tiles.keys.toSet();
    final exposed = session == null
        ? board
        : board.where(session.isExposed).toSet();
    boardScene.show(board, exposed, widget.highlighted);
    final canPick =
        widget.onPick != null && session?.phase == GamePhase.playing;

    void pick(int id) {
      if (!canPick) return;
      final box = context.findRenderObject()! as RenderBox;
      final tile = widget.level.tiles[id]!;
      final origin = boardScene.geometry.center(tile, size);
      widget.onPick!(id, box.localToGlobal(origin));
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: canPick
          ? (details) {
              final id = boardScene.hit(details.localPosition, size);
              if (id != null && exposed.contains(id)) pick(id);
            }
          : null,
      child: CustomPaint(
        foregroundPainter: canPick
            ? _BoardSemantics(
                boardScene,
                size,
                exposed,
                GameText.of(context),
                pick,
              )
            : null,
        child: SceneView(
          boardScene.renderScene,
          camera: boardScene.geometry.camera,
          autoTick: false,
          // A fixed view redraws on moves, and can use fewer pixels than the UI.
          pixelRatio: MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.75),
        ),
      ),
    );
  }
}

class _BoardSemantics extends CustomPainter {
  const _BoardSemantics(
    this.board,
    this.size,
    this.exposed,
    this.text,
    this.pick,
  );

  final BoardScene board;
  final Size size;
  final Set<int> exposed;
  final GameText text;
  final ValueChanged<int> pick;

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (_) => [
        for (final id in exposed)
          if (board.level.tiles[id] case final tile?)
            if (board.visibleTarget(tile, size) case final target?)
              CustomPainterSemantics(
                key: ValueKey(tile.id),
                rect: target,
                properties: SemanticsProperties(
                  label: text.say(
                    '${text.tile(tile.type)}, layer ${tile.layer + 1}',
                    '${text.tile(tile.type)}，第 ${tile.layer + 1} 层',
                  ),
                  textDirection: TextDirection.ltr,
                  button: true,
                  onTap: () => pick(tile.id),
                ),
              ),
      ];

  @override
  bool shouldRebuildSemantics(_BoardSemantics oldDelegate) => true;

  @override
  bool shouldRepaint(_BoardSemantics oldDelegate) => false;

  @override
  void paint(Canvas canvas, Size size) {}
}
