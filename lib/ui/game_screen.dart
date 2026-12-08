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

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  final _feedback = GameFeedback();
  final _screenKey = GlobalKey();
  final _slots = List.generate(GameSession.trayCapacity, (_) => GlobalKey());
  late final AnimationController _motion;
  _MoveAnimation? _flight;
  bool _isPaused = false;
  Set<int> _highlighted = {};
  Timer? _highlightTimer;

  bool get _reduceMotion =>
      widget.settings.reduceMotion || MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _motion.dispose();
    _feedback.dispose();
    super.dispose();
  }

  void _take(int id, Offset origin) {
    if (_isPaused || _motion.isAnimating) return;
    final session = widget.session;
    final oldTray = session.tray;
    final move = session.take(id);
    if (move == null) return;
    final slot =
        _slots[move.slot].currentContext?.findRenderObject() as RenderBox?;
    final screen = _screenKey.currentContext?.findRenderObject() as RenderBox?;
    if (!_reduceMotion && slot != null && screen != null) {
      final target = slot.localToGlobal(slot.size.center(Offset.zero));
      _flight = _MoveAnimation(
        move,
        oldTray,
        screen.globalToLocal(origin),
        screen.globalToLocal(target),
      );
      _motion.duration = Duration(
        milliseconds: move.matched.isEmpty ? 205 : 340,
      );
      _motion.forward(from: 0);
      _highlight(move.unlocked);
    }
    final cue = switch (session.phase) {
      GamePhase.won => GameCue.win,
      GamePhase.rescue || GamePhase.lost => GameCue.rescue,
      _ => move.matched.isEmpty ? GameCue.pick : GameCue.match,
    };
    _feedback.play(cue, widget.settings);
    setState(() {});
    widget.onChanged();
  }

  void _rescue({required bool undo}) {
    final session = widget.session;
    if (!(undo ? session.undo() : session.clearTray())) return;
    _motion.stop();
    _flight = null;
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
                        _ProgressCount(session: session),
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
                        animation: _motion,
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
                          animation: _motion,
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
    final flight = _flight;
    final progress = _motion.value;
    final moving = flight != null && _motion.isAnimating;
    final tray = moving && progress < .63 ? flight.oldTray : session.tray;
    final matched = moving && progress >= .63
        ? flight.move.matched
        : const <Tile>[];
    final danger = session.needsRescue;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: danger ? Palette.alert.withValues(alpha: .6) : Palette.line,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 7),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    text.say('Tray', '槽区'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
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
                          child:
                              matched.isNotEmpty &&
                                  slot >= flight!.move.slot - 2 &&
                                  slot <= flight.move.slot
                              ? ExcludeSemantics(
                                  child: Opacity(
                                    opacity: ((1 - progress) / .37).clamp(0, 1),
                                    child: Transform.scale(
                                      scale: 1 + (progress - .63) * .45,
                                      child: TileToken(
                                        matched[slot - flight.move.slot + 2]
                                            .type,
                                      ),
                                    ),
                                  ),
                                )
                              : slot < tray.length
                              ? Semantics(
                                  label: text.say(
                                    'Slot ${slot + 1}, ${text.tile(tray[slot].type)}',
                                    '第 ${slot + 1} 格，${text.tile(tray[slot].type)}',
                                  ),
                                  child: ExcludeSemantics(
                                    child: TileToken(tray[slot].type),
                                  ),
                                )
                              : const Center(
                                  child: Icon(
                                    Icons.circle,
                                    size: 4,
                                    color: Palette.line,
                                  ),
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
    );
  }

  Widget _buildFlight() {
    final flight = _flight;
    final position = _motion.value;
    if (flight == null || !_motion.isAnimating || position >= .63) {
      return const SizedBox.shrink();
    }
    final progress = Curves.easeInOutCubic.transform(position / .63);
    final center =
        Offset.lerp(flight.origin, flight.target, progress)! -
        Offset(0, math.sin(progress * math.pi) * 24);
    return Stack(
      children: [
        Positioned(
          left: center.dx - 19,
          top: center.dy - 19,
          width: 38,
          height: 38,
          child: ExcludeSemantics(child: TileToken(flight.move.tile.type)),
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
  const _MoveAnimation(this.move, this.oldTray, this.origin, this.target);

  final MoveResult move;
  final List<Tile> oldTray;
  final Offset origin;
  final Offset target;
}

class _ProgressCount extends StatelessWidget {
  const _ProgressCount({required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) {
    final text = GameText.of(context);
    final total = session.level.tiles.length;
    final cleared = total - session.remaining;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 103),
      child: Semantics(
        label: text.say(
          '$cleared of $total tiles cleared',
          '已消除 $cleared 张，共 $total 张',
        ),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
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
