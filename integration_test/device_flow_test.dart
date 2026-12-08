//  device_flow_test.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:convert';
import 'dart:io';

import 'package:flame_learn/game/board_geometry.dart';
import 'package:flame_learn/game/board_scene.dart';
import 'package:flame_learn/game/progress.dart';
import 'package:flame_learn/game/session.dart';
import 'package:flame_learn/main.dart';
import 'package:flame_learn/models/level.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart' show SceneView;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const capture = bool.fromEnvironment('STOREFRONT_SCREENSHOTS');

  testWidgets(
    'plays the tutorial, unlocks the heart board, and reloads progress',
    (tester) async {
      final source = await rootBundle.loadString('assets/levels/boards.json');
      final levels = (jsonDecode(source) as List<dynamic>)
          .map((entry) => Level.fromJson(entry as Map<String, dynamic>))
          .toList();
      final directory = await Directory.systemTemp.createTemp(
        'stack-device-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = _TrackedStore(File('${directory.path}/progress.json'));
      const settings = PlayerSettings(
        language: GameLanguage.english,
        haptics: false,
      );
      await tester.pumpWidget(
        MyApp(
          levels: levels,
          store: store,
          progress: const PlayerProgress(settings: settings),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SceneView), findsOneWidget);
      expect(find.text('Stack & Match'), findsOneWidget);
      if (capture) await binding.takeScreenshot('home');

      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      expect(find.text('Match three in a row'), findsOneWidget);
      if (capture) await binding.takeScreenshot('square');

      for (final level in levels.take(2)) {
        for (final (index, id) in level.solution.indexed) {
          await tester.tapAt(_tilePoint(tester, level, id));
          await tester.pump();
          if (level.id == 1 && index == 0) {
            await tester.tapAt(_tilePoint(tester, level, level.solution[1]));
            expect(find.text('1 / 7'), findsOneWidget);
          }
          await tester.pumpAndSettle();
        }
        expect(find.text('Level cleared!'), findsOneWidget);
        await tester.ensureVisible(find.text('Next level'));
        await tester.tap(find.text('Next level'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Heart'), findsOneWidget);
      if (capture) await binding.takeScreenshot('heart');
      final heart = levels[2];
      await tester.tapAt(_tilePoint(tester, heart, heart.solution.first));
      await tester.pumpAndSettle();
      await store.latestWrite;
      final restored = await ProgressStore(store.file).load(levels);
      expect(restored.completed, 2);
      expect(restored.session?.level, heart);
      expect(restored.session?.tray.single.id, heart.solution.first);
      await tester.pumpWidget(
        MyApp(
          key: UniqueKey(),
          levels: levels,
          store: store,
          progress: restored,
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 7'), findsOneWidget);

      final deepest = levels.last;
      await tester.pumpWidget(
        MyApp(
          key: UniqueKey(),
          levels: levels,
          store: store,
          progress: PlayerProgress(
            completed: deepest.id - 1,
            settings: settings,
            session: GameSession(deepest),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 63'), findsOneWidget);
      expect(find.byType(SceneView), findsOneWidget);
      if (capture) await binding.takeScreenshot('deep-heart');
      await tester.tapAt(_tilePoint(tester, deepest, deepest.solution.first));
      await tester.pumpAndSettle();
      expect(find.text('1 / 7'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final assets = await BoardAssets.load();
      for (final level in levels) {
        final scene = BoardScene(level, assets);
        final session = GameSession(level);
        try {
          for (final id in level.solution) {
            final remaining = session.board.map((tile) => tile.id).toSet();
            scene.show(
              remaining,
              remaining.where(session.isExposed).toSet(),
              {},
            );
            final tile = level.tiles[id]!;
            for (final size in const [Size(288, 300), Size(740, 650)]) {
              final target = scene.visibleTarget(tile, size);
              expect(target, isNotNull, reason: 'Level ${level.id}, tile $id');
              expect(scene.hit(target!.center, size), id);
            }
            expect(session.take(id), isNotNull);
          }
          expect(session.phase, GamePhase.won);
        } finally {
          scene.dispose();
        }
      }
    },
  );
}

Offset _tilePoint(WidgetTester tester, Level level, int id) {
  final finder = find.byType(SceneView);
  final view = tester.widget<SceneView>(finder);
  final size = tester.getSize(finder);
  final target = BoardGeometry(level)
      .visibleTarget(level.tiles[id]!, size, (point) {
        final ray = view.camera!.screenPointToRay(point, size);
        final hit = view.scene!.raycast(ray);
        return int.tryParse(hit?.node.name ?? '');
      });
  expect(target, isNotNull, reason: 'Level ${level.id}, tile $id');
  return tester.getTopLeft(finder) + target!.center;
}

class _TrackedStore extends ProgressStore {
  _TrackedStore(super.file);

  Future<void> latestWrite = Future.value();

  @override
  Future<void> save(PlayerProgress progress) =>
      latestWrite = super.save(progress);
}
