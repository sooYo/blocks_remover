//  main.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'game/progress.dart';
import 'game/session.dart';
import 'models/level.dart';
import 'ui/game_screen.dart';
import 'ui/game_text.dart';
import 'ui/menu_screens.dart';
import 'ui/palette.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const _GameBootstrap());
}

class _GameBootstrap extends StatefulWidget {
  const _GameBootstrap();

  @override
  State<_GameBootstrap> createState() => _GameBootstrapState();
}

class _GameBootstrapState extends State<_GameBootstrap> {
  late var _game = _load();

  Future<(List<Level>, ProgressStore, PlayerProgress)> _load() async {
    final (source, store) = await (
      rootBundle.loadString('assets/levels/boards.json'),
      ProgressStore.open(),
    ).wait;
    final levels = (jsonDecode(source) as List<dynamic>)
        .map((json) => Level.fromJson(json as Map<String, dynamic>))
        .toList();
    return (levels, store, await store.load(levels));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _game,
    builder: (context, snapshot) {
      if (snapshot.data case (final levels, final store, final progress)) {
        return MyApp(levels: levels, store: store, progress: progress);
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: Scaffold(
          body: Center(
            child: snapshot.hasError
                ? FilledButton(
                    onPressed: () => setState(() => _game = _load()),
                    child: const Text('Retry / 重试'),
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      );
    },
  );
}

/// Owns screen navigation and commits progress whenever a game action succeeds.
class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.levels,
    required this.store,
    required this.progress,
  });

  final List<Level> levels;
  final ProgressStore store;
  final PlayerProgress progress;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late var _completed = widget.progress.completed;
  late var _settings = widget.progress.settings;
  late var _session = widget.progress.session;
  var _screen = _Screen.home;

  void _open(_Screen screen) => setState(() => _screen = screen);

  void _start(Level level) {
    setState(() {
      _session = GameSession(level);
      _screen = _Screen.game;
    });
    _save();
  }

  void _play() {
    final session = _session;
    if (session != null && session.phase != GamePhase.won) {
      _open(_Screen.game);
    } else {
      final next = _completed < widget.levels.length ? _completed : 0;
      _start(widget.levels[next]);
    }
  }

  Future<void> _select(BuildContext context, Level level) async {
    final session = _session;
    if (session?.level.id == level.id && session?.phase != GamePhase.won) {
      _open(_Screen.game);
      return;
    }
    if (session != null &&
        (session.remaining < session.level.tiles.length ||
            session.tray.isNotEmpty ||
            !session.hasUndo ||
            !session.hasClear) &&
        (session.phase == GamePhase.playing ||
            session.phase == GamePhase.rescue)) {
      final text = GameText.of(context);
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(text.say('Start a different level?', '开始另一个关卡？')),
          content: Text(
            text.say('This will replace your current round.', '当前这一局会被替换。'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(text.say('Cancel', '取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(text.say('Start level', '开始关卡')),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    _start(level);
  }

  void _turnChanged() {
    final session = _session!;
    if (session.phase == GamePhase.won && session.level.id > _completed) {
      setState(() => _completed = session.level.id);
    }
    _save();
  }

  Future<void> _save() async {
    try {
      await widget.store.save(
        PlayerProgress(
          completed: _completed,
          settings: _settings,
          session: _session,
        ),
      );
    } on FileSystemException {
      if (!mounted) return;
      final messenger = _messenger.currentState;
      messenger?.hideCurrentSnackBar();
      final chinese =
          _settings.language == GameLanguage.chinese ||
          (_settings.language == GameLanguage.system &&
              WidgetsBinding.instance.platformDispatcher.locale.languageCode ==
                  'zh');
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            chinese
                ? '进度保存失败，请检查可用空间。'
                : 'Progress could not be saved. Check your available storage.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: _messenger,
    onGenerateTitle: (context) => GameText.of(context).title,
    theme: _theme,
    supportedLocales: const [Locale('en'), Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: switch (_settings.language) {
      GameLanguage.system => null,
      GameLanguage.english => const Locale('en'),
      GameLanguage.chinese => const Locale('zh', 'CN'),
    },
    home: Builder(
      builder: (context) => switch (_screen) {
        _Screen.home => HomeScreen(
          preview: widget.levels.lastWhere(
            (level) => level.shape == BoardShape.heart && level.chapter == 0,
          ),
          completed: _completed,
          total: widget.levels.length,
          canContinue: _session != null && _session!.phase != GamePhase.won,
          onPlay: _play,
          onLevels: () => _open(_Screen.levels),
          onSettings: () => _open(_Screen.settings),
        ),
        _Screen.levels => LevelsScreen(
          levels: widget.levels,
          completed: _completed,
          onSelect: (level) => _select(context, level),
          onBack: () => _open(_Screen.home),
        ),
        _Screen.settings => SettingsScreen(
          settings: _settings,
          onChanged: (settings) {
            setState(() => _settings = settings);
            _save();
          },
          onBack: () => _open(_Screen.home),
        ),
        _Screen.game => GameScreen(
          key: ObjectKey(_session),
          session: _session!,
          settings: _settings,
          onChanged: _turnChanged,
          onRestart: () => _start(_session!.level),
          onExit: () => _open(_Screen.levels),
          onNext: _session!.level.id < widget.levels.length
              ? () => _start(widget.levels[_session!.level.id])
              : null,
        ),
      },
    ),
  );
}

enum _Screen { home, game, levels, settings }

final _theme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: Palette.background,
  colorScheme: const ColorScheme.dark(
    primary: Palette.accent,
    onPrimary: Palette.onAccent,
    surface: Palette.surface,
    onSurface: Palette.text,
    onSurfaceVariant: Palette.muted,
    outline: Palette.line,
    secondaryContainer: Palette.raised,
    onSecondaryContainer: Palette.accent,
  ),
  textTheme: const TextTheme(
    displaySmall: TextStyle(
      fontSize: 38,
      fontWeight: FontWeight.w900,
      color: Palette.text,
      letterSpacing: -.9,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w800,
      color: Palette.text,
    ),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Palette.background,
    foregroundColor: Palette.text,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      foregroundColor: Palette.accent,
      side: const BorderSide(color: Palette.line),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),
);
