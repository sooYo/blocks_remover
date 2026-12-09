//  session.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import '../models/block.dart';
import '../models/level.dart';

enum GamePhase { playing, rescue, won, lost }

enum SmartMove { none, breakthrough, deepAdvance, trayClutch }

class MoveResult {
  const MoveResult(
    this.tile,
    this.slot,
    this.matched,
    this.unlocked, {
    required this.scoreEarned,
    required this.combo,
    required this.smartMove,
    required this.decisionMultiplier,
  });

  final Tile tile;
  final int slot;
  final List<Tile> matched;
  final Set<int> unlocked;
  final int scoreEarned;
  final int combo;
  final SmartMove smartMove;
  final double decisionMultiplier;

  double get comboMultiplier => 1 + (combo - 1).clamp(0, 4) * .25;
  bool get isOnFire => combo >= 5;
}

/// Owns board, tray, scoring, and reward rules without drawing or platform state.
class GameSession {
  GameSession(this.level) : _board = level.tiles.keys.toSet(), _tray = [];

  factory GameSession.restore(Level level, Map<String, dynamic> json) {
    final current = _Snapshot.fromJson(level, json);
    final previous = json['previous'] as Map<String, dynamic>?;
    return GameSession(level)
      .._restore(current)
      .._previous = previous == null
          ? null
          : _Snapshot.fromJson(level, previous)
      .._usedUndo = json['usedUndo'] as bool
      .._usedClear = json['usedClear'] as bool;
  }

  static const trayCapacity = 7;
  static const comboWindow = Duration(seconds: 6);

  final Level level;
  Set<int> _board;
  List<int> _tray;
  _Snapshot? _previous;
  bool _usedUndo = false;
  bool _usedClear = false;
  int _score = 0;
  int _combo = 0;
  DateTime? _lastMatchAt;
  DateTime? _comboPausedAt;
  Set<int> _deepCandidates = {};

  List<Tile> get board => _board.map((id) => level.tiles[id]!).toList();
  List<Tile> get tray => _tray.map((id) => level.tiles[id]!).toList();
  int get remaining => _board.length + _tray.length;
  int get score => _score;
  int get combo => _combo;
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

  MoveResult? take(int id, {DateTime? at}) {
    if (phase != GamePhase.playing || !isExposed(id)) return null;

    final now = at ?? DateTime.now();
    expireCombo(now);
    final previouslyExposed = _board.where(isExposed).toSet();
    _previous = _snapshot();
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
    var scoreEarned = 0;
    var eventCombo = 0;
    var smartMove = SmartMove.none;
    var decisionQuarters = 4;

    if (matched.isNotEmpty) {
      _combo += 1;
      eventCombo = _combo;
      final matchedIds = matched.map((tile) => tile.id).toSet();
      if (!needsRescue) {
        if (slot >= 5) {
          smartMove = SmartMove.trayClutch;
          decisionQuarters = slot == 6 ? 6 : 5;
        } else if (matchedIds.any(_deepCandidates.contains)) {
          smartMove = SmartMove.deepAdvance;
          decisionQuarters = 5;
        } else if (unlocked.length >= 2) {
          smartMove = SmartMove.breakthrough;
          decisionQuarters = 5;
        }
      }
      final comboQuarters = 4 + (eventCombo - 1).clamp(0, 4);
      scoreEarned = (3 * comboQuarters * decisionQuarters / 16).round();
      _score += scoreEarned;
      _lastMatchAt = now;
      _deepCandidates.removeAll(matchedIds);
    }

    for (final unlockedId in unlocked) {
      if (level.tiles[unlockedId]!.layer < tile.layer) {
        _deepCandidates.add(unlockedId);
      }
    }
    if (needsRescue) _resetCombo();

    return MoveResult(
      tile,
      slot,
      matched,
      unlocked,
      scoreEarned: scoreEarned,
      combo: eventCombo,
      smartMove: smartMove,
      decisionMultiplier: decisionQuarters / 4,
    );
  }

  bool expireCombo([DateTime? at]) {
    final lastMatchAt = _lastMatchAt;
    if (_combo == 0 || lastMatchAt == null || _comboPausedAt != null) {
      return false;
    }
    if ((at ?? DateTime.now()).difference(lastMatchAt) < comboWindow) {
      return false;
    }
    _resetCombo();
    return true;
  }

  Duration? comboRemaining([DateTime? at]) {
    final lastMatchAt = _lastMatchAt;
    if (_combo == 0 || lastMatchAt == null) return null;
    final reference = _comboPausedAt ?? at ?? DateTime.now();
    final remaining = comboWindow - reference.difference(lastMatchAt);
    return remaining > Duration.zero ? remaining : Duration.zero;
  }

  void pauseCombo([DateTime? at]) {
    if (_combo > 0) _comboPausedAt ??= at ?? DateTime.now();
  }

  void resumeCombo([DateTime? at]) {
    final pausedAt = _comboPausedAt;
    if (pausedAt == null) return;
    final lastMatchAt = _lastMatchAt;
    if (lastMatchAt != null) {
      _lastMatchAt = lastMatchAt.add(
        (at ?? DateTime.now()).difference(pausedAt),
      );
    }
    _comboPausedAt = null;
  }

  bool undo() {
    if (phase != GamePhase.rescue || !canUndo) return false;
    _restore(_previous!);
    _resetCombo();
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
    _resetCombo();
    return true;
  }

  Map<String, Object?> toJson() => {
    ..._snapshot().toJson(),
    'previous': _previous?.toJson(),
    'usedUndo': _usedUndo,
    'usedClear': _usedClear,
  };

  _Snapshot _snapshot() => _Snapshot(
    _board.toSet(),
    _tray.toList(),
    _score,
    _combo,
    _lastMatchAt,
    _deepCandidates.toSet(),
  );

  void _restore(_Snapshot snapshot) {
    _board = snapshot.board;
    _tray = snapshot.tray;
    _score = snapshot.score;
    _combo = snapshot.combo;
    _lastMatchAt = snapshot.lastMatchAt;
    _deepCandidates = snapshot.deepCandidates;
    _comboPausedAt = null;
  }

  void _resetCombo() {
    _combo = 0;
    _lastMatchAt = null;
    _comboPausedAt = null;
    _deepCandidates.clear();
  }
}

class _Snapshot {
  const _Snapshot(
    this.board,
    this.tray,
    this.score,
    this.combo,
    this.lastMatchAt,
    this.deepCandidates,
  );

  factory _Snapshot.fromJson(Level level, Map<String, dynamic> json) {
    final board = (json['board'] as List<dynamic>).cast<int>();
    final tray = (json['tray'] as List<dynamic>).cast<int>();
    final ids = {...board, ...tray};
    final score = json['score'] as int? ?? 0;
    final combo = json['combo'] as int? ?? 0;
    final lastMatchMilliseconds = json['lastMatchAt'] as int?;
    final deepCandidates = ((json['deepCandidates'] as List<dynamic>?) ?? [])
        .cast<int>()
        .toSet();
    if (ids.length != board.length + tray.length ||
        tray.length > GameSession.trayCapacity ||
        !ids.every(level.tiles.containsKey) ||
        !deepCandidates.every(level.tiles.containsKey) ||
        score < 0 ||
        combo < 0) {
      throw const FormatException('Invalid game state');
    }
    return _Snapshot(
      board.toSet(),
      tray.toList(),
      score,
      combo,
      lastMatchMilliseconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastMatchMilliseconds),
      deepCandidates,
    );
  }

  final Set<int> board;
  final List<int> tray;
  final int score;
  final int combo;
  final DateTime? lastMatchAt;
  final Set<int> deepCandidates;

  Map<String, Object?> toJson() => {
    'board': board.toList(),
    'tray': tray.toList(),
    'score': score,
    'combo': combo,
    'lastMatchAt': lastMatchAt?.millisecondsSinceEpoch,
    'deepCandidates': deepCandidates.toList(),
  };
}
