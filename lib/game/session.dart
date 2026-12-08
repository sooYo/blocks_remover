//  session.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import '../models/block.dart';
import '../models/level.dart';

enum GamePhase { playing, rescue, won, lost }

class MoveResult {
  const MoveResult(this.tile, this.slot, this.matched, this.unlocked);

  final Tile tile;
  final int slot;
  final List<Tile> matched;
  final Set<int> unlocked;
}

/// Owns the board and tray rules without any drawing, animation or platform state.
class GameSession {
  GameSession(this.level) : _board = level.tiles.keys.toSet(), _tray = [];

  factory GameSession.restore(Level level, Map<String, dynamic> json) {
    final current = _Position.fromJson(level, json);
    final previous = json['previous'] as Map<String, dynamic>?;
    return GameSession(level)
      .._board = current.board
      .._tray = current.tray
      .._previous = previous == null
          ? null
          : _Position.fromJson(level, previous)
      .._usedUndo = json['usedUndo'] as bool
      .._usedClear = json['usedClear'] as bool;
  }

  static const trayCapacity = 7;
  final Level level;
  Set<int> _board;
  List<int> _tray;
  _Position? _previous;
  bool _usedUndo = false;
  bool _usedClear = false;

  List<Tile> get board => _board.map((id) => level.tiles[id]!).toList();
  List<Tile> get tray => _tray.map((id) => level.tiles[id]!).toList();
  int get remaining => _board.length + _tray.length;
  bool get hasUndo => !_usedUndo;
  bool get hasClear => !_usedClear;
  bool get canUndo => hasUndo && _previous != null;
  bool get needsRescue =>
      _tray.length == trayCapacity || (_board.isEmpty && _tray.isNotEmpty);

  GamePhase get phase {
    if (remaining == 0) return GamePhase.won;
    if (!needsRescue) return GamePhase.playing;
    return canUndo || hasClear ? GamePhase.rescue : GamePhase.lost;
  }

  bool isExposed(int id) =>
      _board.contains(id) && !level.blockers[id]!.any(_board.contains);

  MoveResult? take(int id) {
    if (phase != GamePhase.playing || !isExposed(id)) return null;

    final previouslyExposed = _board.where(isExposed).toSet();
    _previous = _Position(_board.toSet(), _tray.toList());
    _board.remove(id);
    final slot = _tray.length;
    _tray.add(id);
    final tile = level.tiles[id]!;
    final matched = <Tile>[];

    // An append can only complete a match at the end of the tray.
    if (_tray.length >= 3) {
      final start = _tray.length - 3;
      if (_tray.skip(start).every((id) => level.tiles[id]!.type == tile.type)) {
        matched.addAll(_tray.skip(start).map((id) => level.tiles[id]!));
        _tray.removeRange(start, _tray.length);
      }
    }

    final unlocked = _board
        .where(isExposed)
        .toSet()
        .difference(previouslyExposed);
    return MoveResult(tile, slot, matched, unlocked);
  }

  bool undo() {
    if (phase != GamePhase.rescue || !canUndo) return false;
    final previous = _previous!;
    _board = previous.board;
    _tray = previous.tray;
    _previous = null;
    _usedUndo = true;
    return true;
  }

  bool clearTray() {
    if (phase != GamePhase.rescue || !hasClear) return false;
    _board.addAll(_tray);
    _tray.clear();
    _previous = null;
    _usedClear = true;
    return true;
  }

  Map<String, Object?> toJson() => {
    ..._Position(_board, _tray).toJson(),
    'previous': _previous?.toJson(),
    'usedUndo': _usedUndo,
    'usedClear': _usedClear,
  };
}

class _Position {
  const _Position(this.board, this.tray);

  factory _Position.fromJson(Level level, Map<String, dynamic> json) {
    final board = (json['board'] as List<dynamic>).cast<int>();
    final tray = (json['tray'] as List<dynamic>).cast<int>();
    final ids = {...board, ...tray};
    if (ids.length != board.length + tray.length ||
        tray.length > GameSession.trayCapacity ||
        !ids.every(level.tiles.containsKey)) {
      throw const FormatException('Invalid tile positions');
    }
    return _Position(board.toSet(), tray.toList());
  }

  final Set<int> board;
  final List<int> tray;

  Map<String, Object> toJson() => {
    'board': board.toList(),
    'tray': tray.toList(),
  };
}
