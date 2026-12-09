//  game_screen.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/feedback.dart';
import '../game/progress.dart';
import '../game/session.dart';
import '../models/block.dart';
import 'board_view.dart';
import 'game_text.dart';
import 'palette.dart';
import 'tile_style.dart';

/// A round keeps one stable board from first move through rescue and completion.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.session,
    required this.settings,
    required this.onChanged,
    required this.onRestart,
    required this.onExit,
    this.onNext,
  });

  final GameSession session;
  final PlayerSettings settings;
  final VoidCallback onChanged;
  final VoidCallback onRestart;
  final VoidCallback onExit;
  final VoidCallback? onNext;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final _feedback = GameFeedback();
  final _screenKey = GlobalKey();
  final _slots = List.generate(GameSession.trayCapacity, (_) => GlobalKey());
  late final AnimationController _heatPulse;
  final List<_MoveAnimation> _flights = [];
  late final AnimationController _scoreMotion;
  int _scoreStart = 0;
  int _scoreEnd = 0;
  int _scoreEarned = 0;
  MoveResult? _reward;
  bool _isPaused = false;
  Set<int> _highlighted = {};
  Timer? _highlightTimer;
  Timer? _comboTimer;
  Timer? _rewardTimer;

  bool get _reduceMotion =>
      widget.settings.reduceMotion || MediaQuery.disableAnimationsOf(context);

  Listenable get _animationListenable => Listenable.merge([
    _heatPulse,
    _scoreMotion,
    ..._flights.map((flight) => flight.controller),
  ]);

  @override
  void initState() {
    super.initState();
    _scoreStart = widget.session.score;
    _scoreEnd = widget.session.score;
    _heatPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scoreMotion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _scheduleComboExpiry();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncHeatPulse();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _comboTimer?.cancel();
    _rewardTimer?.cancel();
    for (final flight in _flights) {
      flight.dispose();
    }
    _scoreMotion.dispose();
    _heatPulse.dispose();
    _feedback.dispose();
    super.dispose();
  }

  void _take(int id, Offset origin) {
    if (_isPaused) return;
    final session = widget.session;
    final scoreBefore = session.score;
    final move = session.take(id);
    if (move == null) return;
    if (move.scoreEarned > 0) {
      _scoreStart = scoreBefore;
      _scoreEnd = session.score;
      _scoreEarned = move.scoreEarned;
      _scoreMotion.forward(from: 0);
    }
    _syncHeatPulse();
    final slot =
        _slots[move.slot].currentContext?.findRenderObject() as RenderBox?;
    final screen = _screenKey.currentContext?.findRenderObject() as RenderBox?;
    if (slot != null && screen != null) {
      final target = slot.localToGlobal(slot.size.center(Offset.zero));
      final flight = _MoveAnimation(
        vsync: this,
        move: move,
        origin: screen.globalToLocal(origin),
        target: screen.globalToLocal(target),
        reduceMotion: _reduceMotion,
        duration: Duration(
          milliseconds: _reduceMotion
              ? (move.matched.isEmpty ? 120 : 200)
              : (move.matched.isEmpty ? 380 : 850),
        ),
        onComplete: (flight) {
          _flights.remove(flight);
          if (mounted) setState(() {});
        },
      );
      _flights.add(flight);
      if (!_reduceMotion) _highlight(move.unlocked);
    }
    _presentReward(move);
    final cue = switch (session.phase) {
      GamePhase.won => GameCue.win,
      _ when move.matched.isNotEmpty => GameCue.match,
      GamePhase.rescue || GamePhase.lost => GameCue.rescue,
      _ => move.matched.isEmpty ? GameCue.pick : GameCue.match,
    };
    _feedback.play(cue, widget.settings);
    setState(() {});
    widget.onChanged();
  }

  void _presentReward(MoveResult move) {
    if (move.matched.isEmpty) {
      if (widget.session.needsRescue) _resetRewardFeedback();
      return;
    }
    _rewardTimer?.cancel();
    _reward = move;
    _rewardTimer = Timer(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      setState(() => _reward = null);
    });
    if (widget.session.combo > 0) _scheduleComboExpiry();
    _syncHeatPulse();
  }

  void _scheduleComboExpiry() {
    _comboTimer?.cancel();
    final remaining = widget.session.comboRemaining();
    if (remaining == null) return;
    _comboTimer = Timer(remaining, () {
      if (!mounted || !widget.session.expireCombo()) return;
      _rewardTimer?.cancel();
      _reward = null;
      _syncHeatPulse();
      setState(() {});
      widget.onChanged();
    });
  }

  void _syncHeatPulse() {
    final shouldPulse = widget.session.combo >= 2 && !_reduceMotion;
    if (shouldPulse && !_heatPulse.isAnimating) {
      _heatPulse.repeat(reverse: true);
    } else if (!shouldPulse && _heatPulse.isAnimating) {
      _heatPulse.stop();
      _heatPulse.value = 0;
    }
  }

  void _resetRewardFeedback() {
    _comboTimer?.cancel();
    _rewardTimer?.cancel();
    _reward = null;
    _syncHeatPulse();
  }

  void _rescue({required bool undo}) {
    final session = widget.session;
    if (!(undo ? session.undo() : session.clearTray())) return;
    for (final flight in _flights.toList()) {
      flight.dispose();
    }
    _flights.clear();
    _resetRewardFeedback();
    if (!_reduceMotion) {
      _highlight(
        session.board
            .where((tile) => session.isExposed(tile.id))
            .map((tile) => tile.id)
            .toSet(),
      );
    }
    _feedback.play(GameCue.pick, widget.settings);
    setState(() {});
    widget.onChanged();
  }

  void _highlight(Set<int> ids) {
    _highlightTimer?.cancel();
    _highlighted = ids;
    if (ids.isNotEmpty) {
      _highlightTimer = Timer(const Duration(milliseconds: 240), () {
        setState(() => _highlighted = {});
      });
    }
  }

  Future<void> _pause() async {
    if (_isPaused) return;
    final text = GameText.of(context);
    _isPaused = true;
    _comboTimer?.cancel();
    widget.session.pauseCombo();
    final action = await showModalBottomSheet<_PauseAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                text.say('Game paused', '游戏已暂停'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(text.say('Resume', '继续游戏')),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, _PauseAction.restart),
                child: Text(text.say('Restart level', '重开本关')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, _PauseAction.exit),
                child: Text(text.say('Back to levels', '返回关卡')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _isPaused = false;
    widget.session.resumeCombo();
    _scheduleComboExpiry();
    switch (action) {
      case _PauseAction.restart:
        widget.onRestart();
      case _PauseAction.exit:
        widget.onExit();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final text = GameText.of(context);
    final title = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1190),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sideBySide =
                      constraints.maxWidth >= 790 &&
                      constraints.maxWidth > constraints.maxHeight;
                  final needsScroll =
                      !sideBySide &&
                      (constraints.maxHeight < 570 ||
                          MediaQuery.textScalerOf(context).scale(14) > 18);
                  final header = Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: [
                        _CircleControl(
                          icon: Icons.pause_rounded,
                          label: text.say('Pause', '暂停'),
                          onPressed: _pause,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text.level(session.level.id),
                                style: title.titleLarge,
                              ),
                              Text(
                                text.chapter(session.level.chapter),
                                style: title.bodySmall?.copyWith(
                                  color: Palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedBuilder(
                          animation: _scoreMotion,
                          builder: (context, _) => _ScoreProgress(
                            session: session,
                            score: _scoreMotion.isAnimating
                                ? (_scoreStart +
                                          (_scoreEnd - _scoreStart) *
                                              Curves.easeOutCubic.transform(
                                                _scoreMotion.value,
                                              ))
                                      .round()
                                : session.score,
                            scoreEarned: _scoreEarned,
                            scoreProgress: _scoreMotion.value,
                          ),
                        ),
                      ],
                    ),
                  );
                  final board = ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(color: Palette.line),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          BoardView(
                            level: session.level,
                            session: session,
                            highlighted: _highlighted,
                            onPick: _take,
                          ),
                          Positioned(
                            top: 12,
                            left: 13,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Palette.background.withValues(
                                    alpha: .86,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    text.shape(session.level.shape),
                                    style: const TextStyle(
                                      color: Palette.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                  final controls = Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedBuilder(
                        animation: _animationListenable,
                        builder: (context, _) => _buildTray(text),
                      ),
                      const SizedBox(height: 12),
                      _buildStatus(text),
                    ],
                  );
                  final padded = Padding(
                    padding: EdgeInsets.fromLTRB(
                      sideBySide ? 24 : 16,
                      8,
                      sideBySide ? 24 : 16,
                      12,
                    ),
                    child: sideBySide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: board),
                              const SizedBox(width: 22),
                              SizedBox(
                                width: math.min(
                                  378,
                                  constraints.maxWidth * .38,
                                ),
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [header, controls],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              header,
                              if (needsScroll)
                                SizedBox(height: 300, child: board)
                              else
                                Expanded(child: board),
                              const SizedBox(height: 14),
                              controls,
                            ],
                          ),
                  );
                  return Stack(
                    key: _screenKey,
                    fit: StackFit.expand,
                    children: [
                      if (needsScroll)
                        SingleChildScrollView(child: padded)
                      else
                        padded,
                      IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _animationListenable,
                          builder: (context, _) => _buildFlight(),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTray(GameText text) {
    final session = widget.session;
    final matchingFlights = _flights
        .where((flight) => flight.move.matched.isNotEmpty)
        .toList();
    final flight = matchingFlights.isEmpty ? null : matchingFlights.last;
    final progress = flight?.controller.value ?? 0;
    final moving = flight != null;
    final flightEnd = flight?.flightEnd ?? 1;
    final matching =
        moving && flight.move.matched.isNotEmpty && progress >= flightEnd;
    final matchProgress = matching
        ? ((progress - flightEnd) / (1 - flightEnd)).clamp(0.0, 1.0)
        : 0.0;
    final tray = session.tray;
    final pendingTiles = _flights
        .where((flight) => flight.move.matched.isEmpty)
        .map((flight) => flight.move.tile.id)
        .toSet();
    final danger = session.needsRescue;
    final heatColor = switch (session.combo) {
      >= 5 => Palette.hot,
      >= 3 => Palette.warm,
      >= 2 => Palette.accent,
      _ => Palette.line,
    };
    final pulse = session.combo >= 2 ? _heatPulse.value : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: danger
                  ? Palette.alert.withValues(alpha: .6)
                  : Color.lerp(heatColor, Palette.text, pulse * .18)!,
              width: session.combo >= 3 ? 1.5 : 1,
            ),
            boxShadow: session.combo >= 2 && !_reduceMotion
                ? [
                    BoxShadow(
                      color: heatColor.withValues(alpha: .12 + pulse * .12),
                      blurRadius: 12 + pulse * 8,
                      spreadRadius: pulse * 2,
                    ),
                  ]
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 7),
                  child: Row(
                    children: [
                      Text(
                        text.say('Tray', '槽区'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (session.combo >= 2) ...[
                        const SizedBox(width: 8),
                        Semantics(
                          label: text.say(
                            'Combo x${session.combo}',
                            '连击 x${session.combo}',
                          ),
                          child: _HeatMeter(
                            level: session.combo.clamp(1, 5),
                            color: heatColor,
                            pulse: pulse,
                          ),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        '${session.tray.length} / ${GameSession.trayCapacity}',
                        style: TextStyle(
                          color: danger ? Palette.alert : Palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: text.say(
                    'Tray, ${session.tray.length} of 7',
                    '槽区，已占用 ${session.tray.length} 格，共 7 格',
                  ),
                  child: Row(
                    children: [
                      for (
                        var slot = 0;
                        slot < GameSession.trayCapacity;
                        slot++
                      ) ...[
                        if (slot > 0) const SizedBox(width: 4),
                        Expanded(
                          child: AspectRatio(
                            key: _slots[slot],
                            aspectRatio: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Palette.background,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: Palette.line),
                              ),
                              child: _buildTraySlot(
                                text,
                                slot,
                                tray,
                                flight,
                                pendingTiles,
                                matching,
                                matchProgress,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (matching && !_reduceMotion)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _MatchParticlePainter(
                  progress: matchProgress,
                  color: tileStyles[flight.move.tile.type]!.tint,
                  firstSlot: flight.move.slot - 2,
                  strong:
                      flight.move.combo >= 3 ||
                      flight.move.smartMove == SmartMove.trayClutch,
                ),
              ),
            ),
          ),
        if (_reward case final reward?)
          Positioned(
            right: 14,
            top: -26,
            child: _RewardBadge(text: text, reward: reward),
          ),
      ],
    );
  }

  Widget _buildTraySlot(
    GameText text,
    int slot,
    List<Tile> tray,
    _MoveAnimation? flight,
    Set<int> pendingTiles,
    bool matching,
    double matchProgress,
  ) {
    if (flight != null &&
        slot >= flight.move.slot - 2 &&
        slot <= flight.move.slot) {
      final matchIndex = slot - flight.move.slot + 2;
      final tile = flight.move.matched[matchIndex];
      if (!matching) {
        // Keep landed tiles in place while the final tile is still in flight.
        if (slot == flight.move.slot || pendingTiles.contains(tile.id)) {
          return const SizedBox.shrink();
        }
        return ExcludeSemantics(child: TileToken(tile.type));
      }
      final gather = Curves.easeOut.transform(
        (matchProgress / .28).clamp(0.0, 1.0),
      );
      final burst = ((matchProgress - .28) / .42).clamp(0.0, 1.0);
      final opacity = matchProgress < .7 ? 1.0 : (1 - matchProgress) / .3;
      return ExcludeSemantics(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset((1 - matchIndex) * gather * 8, -gather * 3),
            child: Transform.scale(
              scale: 1 + math.sin(burst * math.pi) * .1 - burst * .12,
              child: TileToken(tile.type),
            ),
          ),
        ),
      );
    }
    if (slot < tray.length) {
      if (pendingTiles.contains(tray[slot].id)) return const SizedBox.shrink();
      return Semantics(
        label: text.say(
          'Slot ${slot + 1}, ${text.tile(tray[slot].type)}',
          '第 ${slot + 1} 格，${text.tile(tray[slot].type)}',
        ),
        child: ExcludeSemantics(child: TileToken(tray[slot].type)),
      );
    }
    return const Center(
      child: Icon(Icons.circle, size: 4, color: Palette.line),
    );
  }

  Widget _buildFlight() {
    return Stack(
      children: [for (final flight in _flights) _flightTile(flight)],
    );
  }

  Widget _flightTile(_MoveAnimation flight) {
    final position = flight.controller.value;
    if (position >= flight.flightEnd) return const SizedBox.shrink();
    final normalized = position / flight.flightEnd;
    final progress = Curves.easeOutCubic.transform(normalized);
    final center =
        Offset.lerp(flight.origin, flight.target, progress)! -
        Offset(
          0,
          math.sin(progress * math.pi) * (flight.reduceMotion ? 0 : 34),
        );
    final opacity = flight.reduceMotion ? 1 - normalized : 1.0;
    return Stack(
      children: [
        Positioned(
          left: center.dx - 19,
          top: center.dy - 19,
          width: 38,
          height: 38,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: ExcludeSemantics(child: TileToken(flight.move.tile.type)),
          ),
        ),
      ],
    );
  }

  Widget _buildStatus(GameText text) {
    final session = widget.session;
    switch (session.phase) {
      case GamePhase.rescue:
        return _StatusPanel(
          icon: Icons.auto_fix_high_rounded,
          tint: Palette.alert,
          title: session.tray.length == GameSession.trayCapacity
              ? text.say('Tray full', '槽区已满')
              : text.say('Tiles left in the tray', '槽内还有牌'),
          detail: text.say('Use a tool to keep going.', '使用道具继续本局。'),
          actions: [
            OutlinedButton.icon(
              onPressed: session.canUndo ? () => _rescue(undo: true) : null,
              icon: const Icon(Icons.undo_rounded),
              label: Text(text.say('Undo', '回退一步')),
            ),
            FilledButton.icon(
              onPressed: session.hasClear ? () => _rescue(undo: false) : null,
              icon: const Icon(Icons.layers_clear_rounded),
              label: Text(text.say('Clear tray', '清空槽区')),
            ),
          ],
        );
      case GamePhase.won:
        return _StatusPanel(
          icon: Icons.celebration_rounded,
          tint: Palette.success,
          title: text.say('Level cleared!', '通关啦！'),
          detail: text.say('Every tile matched.', '所有卡片都已消除。'),
          actions: [
            if (widget.onNext != null)
              FilledButton(
                onPressed: widget.onNext,
                child: Text(text.say('Next level', '下一关')),
              )
            else
              FilledButton(
                onPressed: widget.onExit,
                child: Text(text.say('Back to levels', '返回关卡')),
              ),
          ],
        );
      case GamePhase.lost:
        return _StatusPanel(
          icon: Icons.refresh_rounded,
          tint: Palette.alert,
          title: text.say('Out of tools', '道具已用完'),
          detail: text.say(
            'Try a different order on the same board.',
            '重开后可以试试另一种取牌顺序。',
          ),
          actions: [
            FilledButton(
              onPressed: widget.onRestart,
              child: Text(text.say('Try again', '再试一次')),
            ),
          ],
        );
      case GamePhase.playing:
        final (title, detail) = switch (session.level.id) {
          1 => (
            text.say('Match three in a row', '连续三张即可消除'),
            text.say(
              'Tap an uncovered tile. Three identical tiles next to each other will clear.',
              '点击未被遮住的牌。连续三张相同的牌会消除。',
            ),
          ),
          2 => (
            text.say('Look for lighter tiles', '先看亮色牌面'),
            text.say(
              'Remove the tiles above to reveal the darker ones.',
              '移开上面的牌，就能解锁深色牌。',
            ),
          ),
          3 => (
            text.say('Plan your order', '留意取牌顺序'),
            text.say(
              'A different tile between two matches breaks the run.',
              '同类牌之间夹着别的牌时，凑齐三张也不会消除。',
            ),
          ),
          _ => (
            text.say('Rescue tools', '救援道具'),
            text.say(
              'Undo ${session.hasUndo ? 1 : 0}  ·  Clear tray ${session.hasClear ? 1 : 0}',
              '回退 ${session.hasUndo ? 1 : 0} 次  ·  清槽 ${session.hasClear ? 1 : 0} 次',
            ),
          ),
        };
        return _StatusPanel(
          icon: Icons.lightbulb_outline_rounded,
          tint: Palette.accent,
          title: title,
          detail: detail,
        );
    }
  }
}

enum _PauseAction { restart, exit }

class _MoveAnimation {
  _MoveAnimation({
    required TickerProvider vsync,
    required this.move,
    required this.origin,
    required this.target,
    required this.reduceMotion,
    required Duration duration,
    required this.onComplete,
  }) : controller = AnimationController(vsync: vsync, duration: duration) {
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) onComplete(this);
    });
    controller.forward();
  }

  final MoveResult move;
  final Offset origin;
  final Offset target;
  final bool reduceMotion;
  final ValueChanged<_MoveAnimation> onComplete;
  final AnimationController controller;

  double get flightEnd => move.matched.isEmpty ? 1 : (reduceMotion ? .6 : .45);

  void dispose() => controller.dispose();
}

class _RewardBadge extends StatelessWidget {
  const _RewardBadge({required this.text, required this.reward});

  final GameText text;
  final MoveResult reward;

  @override
  Widget build(BuildContext context) {
    final action = switch (reward.smartMove) {
      SmartMove.none => null,
      SmartMove.breakthrough => text.say('Breakthrough', '破局'),
      SmartMove.deepAdvance => text.say('Deep advance', '深入推进'),
      SmartMove.trayClutch => text.say('Tray clutch', '槽尾绝杀'),
    };
    final combo = reward.combo >= 2
        ? text.say('Combo x${reward.combo}', '连击 x${reward.combo}')
        : null;
    final title = reward.isOnFire
        ? text.say('In the zone', '渐入佳境')
        : (combo ?? action ?? text.say('Matched', '消除成功'));
    final detail = '+${reward.scoreEarned}';
    final accent = reward.isOnFire
        ? Palette.hot
        : reward.smartMove == SmartMove.none
        ? Palette.accent
        : Palette.warm;
    final icon = switch (reward.smartMove) {
      SmartMove.none =>
        reward.isOnFire
            ? Icons.local_fire_department_rounded
            : Icons.bolt_rounded,
      SmartMove.breakthrough => Icons.hub_rounded,
      SmartMove.deepAdvance => Icons.south_rounded,
      SmartMove.trayClutch => Icons.local_fire_department_rounded,
    };
    return Semantics(
      liveRegion: true,
      label: '$title, $detail',
      child: SizedBox(
        width: 78,
        height: 78,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Palette.background.withValues(alpha: .9),
                border: Border.all(color: accent, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: .35),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(icon, color: accent, size: 28),
              ),
            ),
            Positioned(
              bottom: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  child: Text(
                    reward.combo >= 2 ? 'x${reward.combo}' : detail,
                    style: const TextStyle(
                      color: Palette.onAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeatMeter extends StatelessWidget {
  const _HeatMeter({
    required this.level,
    required this.color,
    required this.pulse,
  });

  final int level;
  final Color color;
  final double pulse;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var index = 1; index <= 5; index++) ...[
        if (index > 1) const SizedBox(width: 2),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 5,
          height: 6 + index * 1.5,
          decoration: BoxDecoration(
            color: index <= level
                ? color.withValues(
                    alpha: index == level ? .72 + pulse * .28 : 1,
                  )
                : Palette.line,
            borderRadius: BorderRadius.circular(3),
            boxShadow: index == level && level >= 5
                ? [BoxShadow(color: color.withValues(alpha: .7), blurRadius: 7)]
                : null,
          ),
        ),
      ],
    ],
  );
}

class _MatchParticlePainter extends CustomPainter {
  const _MatchParticlePainter({
    required this.progress,
    required this.color,
    required this.firstSlot,
    required this.strong,
  });

  final double progress;
  final Color color;
  final int firstSlot;
  final bool strong;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;
    for (var sourceIndex = 0; sourceIndex < 3; sourceIndex++) {
      final origin = Offset(
        size.width * ((firstSlot + sourceIndex + .5) / 7),
        size.height * .68,
      );
      final ringProgress = Curves.easeOutCubic.transform(t);
      paint
        ..color = color.withValues(alpha: (1 - t) * .36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawCircle(origin, 10 + ringProgress * (strong ? 42 : 30), paint);
      paint
        ..color = Palette.text.withValues(alpha: math.pow(1 - t, 2).toDouble())
        ..style = PaintingStyle.fill;
      canvas.drawCircle(origin, (1 - t) * (strong ? 15 : 11), paint);

      final count = strong ? 24 : 16;
      for (var index = 0; index < count; index++) {
        final seed = sourceIndex * 37 + index * 17;
        final angle = index * math.pi * 2 / count + (seed % 11) * .035;
        final speed = 28.0 + (seed % 43) + (index.isEven ? 14 : 0);
        final drift = Offset(math.cos(angle), math.sin(angle)) * speed * t;
        final gravity = Offset(0, (22 + seed % 24) * t * t);
        final position = origin + drift + gravity;
        final life = ((t - (seed % 7) * .018) / (1 - (seed % 7) * .018)).clamp(
          0.0,
          1.0,
        );
        final opacity = math.pow(1 - life, 1.6).toDouble();
        final radius = (2.2 + (seed % 5) * .45) * (1 - life * .55);
        paint.color = Color.lerp(
          color,
          index.isEven ? Palette.warm : Palette.text,
          (index % 5) / 5,
        )!.withValues(alpha: opacity);
        if (index % 4 == 0) {
          canvas.save();
          canvas.translate(position.dx, position.dy);
          canvas.rotate(angle + t * (index.isEven ? 8 : -8));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: radius * 2.4,
                height: radius,
              ),
              Radius.circular(radius),
            ),
            paint,
          );
          canvas.restore();
        } else {
          canvas.drawCircle(position, radius, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MatchParticlePainter oldDelegate) =>
      progress != oldDelegate.progress ||
      color != oldDelegate.color ||
      firstSlot != oldDelegate.firstSlot ||
      strong != oldDelegate.strong;
}

class _ScoreProgress extends StatelessWidget {
  const _ScoreProgress({
    required this.session,
    required this.score,
    required this.scoreEarned,
    required this.scoreProgress,
  });

  final GameSession session;
  final int score;
  final int scoreEarned;
  final double scoreProgress;

  @override
  Widget build(BuildContext context) {
    final text = GameText.of(context);
    final total = session.level.tiles.length;
    final cleared = total - session.remaining;
    final scorePhase = Curves.easeOutCubic.transform(
      (scoreProgress / .45).clamp(0.0, 1.0),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 92),
      child: Semantics(
        label: text.say(
          '$score points, $cleared of $total tiles cleared',
          '$score 分，已消除 $cleared 张，共 $total 张',
        ),
        excludeSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  text.say('$score pts', '$score 分'),
                  style: const TextStyle(
                    color: Palette.warm,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$cleared / $total',
                  style: const TextStyle(
                    color: Palette.accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: cleared / total,
                    minHeight: 5,
                    color: Palette.accent,
                    backgroundColor: Palette.raised,
                  ),
                ),
              ],
            ),
            if (scoreEarned > 0 && scoreProgress < .72)
              Positioned(
                right: 0,
                top: -8 - scorePhase * 18,
                child: Opacity(
                  opacity: (1 - scoreProgress / .72).clamp(0.0, 1.0),
                  child: Text(
                    '+$scoreEarned',
                    style: const TextStyle(
                      color: Palette.warm,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Palette.hot, blurRadius: 8)],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CircleControl extends StatelessWidget {
  const _CircleControl({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.tint,
    required this.title,
    required this.detail,
    this.actions = const [],
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
    decoration: BoxDecoration(
      color: Palette.surface,
      border: Border.all(color: Palette.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: tint),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: actions.isNotEmpty,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tint,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 1),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: actions,
            ),
          ),
      ],
    ),
  );
}
