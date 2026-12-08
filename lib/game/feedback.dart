//  feedback.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'progress.dart';

enum GameCue { pick, match, rescue, win }

/// Plays short bundled cues and optional haptics without blocking a move.
class GameFeedback {
  AudioPlayer? _player;

  void play(GameCue cue, PlayerSettings settings) {
    if (settings.haptics) {
      unawaited(switch (cue) {
        GameCue.pick => HapticFeedback.selectionClick(),
        GameCue.rescue => HapticFeedback.mediumImpact(),
        _ => HapticFeedback.lightImpact(),
      });
    }
    if (settings.sound) unawaited(_playSound(cue));
  }

  Future<void> _playSound(GameCue cue) async {
    try {
      final player = _player ??= AudioPlayer();
      await player.play(AssetSource('audio/${cue.name}.wav'));
    } on PlatformException {
      // The game remains playable if audio is unavailable.
    } on MissingPluginException {
      // Widget tests also run without a native audio session.
    }
  }

  void dispose() {
    final player = _player;
    if (player != null) unawaited(player.dispose());
  }
}
