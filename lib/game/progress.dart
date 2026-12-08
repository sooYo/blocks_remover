//  progress.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/level.dart';
import 'session.dart';

enum GameLanguage { system, english, chinese }

class PlayerSettings {
  const PlayerSettings({
    this.sound = true,
    this.haptics = true,
    this.reduceMotion = false,
    this.language = GameLanguage.system,
  });

  factory PlayerSettings.fromJson(Map<String, dynamic> json) => PlayerSettings(
    sound: json['sound'] != false,
    haptics: json['haptics'] != false,
    reduceMotion: json['reduceMotion'] == true,
    language: GameLanguage.values.firstWhere(
      (language) => language.name == json['language'],
      orElse: () => GameLanguage.system,
    ),
  );

  final bool sound;
  final bool haptics;
  final bool reduceMotion;
  final GameLanguage language;

  PlayerSettings copyWith({
    bool? sound,
    bool? haptics,
    bool? reduceMotion,
    GameLanguage? language,
  }) => PlayerSettings(
    sound: sound ?? this.sound,
    haptics: haptics ?? this.haptics,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    language: language ?? this.language,
  );

  Map<String, Object> toJson() => {
    'sound': sound,
    'haptics': haptics,
    'reduceMotion': reduceMotion,
    'language': language.name,
  };
}

class PlayerProgress {
  const PlayerProgress({
    this.completed = 0,
    this.settings = const PlayerSettings(),
    this.session,
  });

  final int completed;
  final PlayerSettings settings;
  final GameSession? session;
}

/// A single local file keeps each turn, its undo snapshot, and unlocks consistent.
class ProgressStore {
  ProgressStore(this.file);

  static Future<ProgressStore> open() async {
    final directory = await getApplicationSupportDirectory();
    return ProgressStore(File('${directory.path}/stack-progress.json'));
  }

  final File file;
  Future<void> _pending = Future.value();

  Future<PlayerProgress> load(List<Level> levels) async {
    if (!await file.exists()) return const PlayerProgress();
    final String source;
    try {
      source = await file.readAsString();
    } on FileSystemException {
      if (!await file.exists()) return const PlayerProgress();
      rethrow;
    }
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(source) as Map<String, dynamic>;
    } on FormatException {
      return const PlayerProgress();
    } on TypeError {
      return const PlayerProgress();
    }
    final completed = json['completed'];
    final settings = json['settings'];
    final completedCount = completed is int
        ? completed.clamp(0, levels.length)
        : 0;
    GameSession? session;

    // Incompatible or corrupt boards can be restarted without losing unlocks.
    if (json['version'] == 1) {
      final level = json['level'];
      final state = json['session'];
      if (level is int &&
          level > 0 &&
          level <= levels.length &&
          level <= completedCount + 1 &&
          state is Map<String, dynamic>) {
        try {
          session = GameSession.restore(levels[level - 1], state);
        } on FormatException {
          session = null;
        } on TypeError {
          session = null;
        }
      }
    }
    return PlayerProgress(
      completed: completedCount,
      settings: settings is Map<String, dynamic>
          ? PlayerSettings.fromJson(settings)
          : const PlayerSettings(),
      session: session,
    );
  }

  Future<void> save(PlayerProgress progress) {
    final snapshot = jsonEncode({
      'version': 1,
      'completed': progress.completed,
      'settings': progress.settings.toJson(),
      'level': progress.session?.level.id,
      'session': progress.session?.toJson(),
    });
    final write = _pending.then((_) async {
      await file.parent.create(recursive: true);
      final temporary = File('${file.path}.tmp');
      await temporary.writeAsString(snapshot, flush: true);
      await temporary.rename(file.path);
    });
    _pending = write.then((_) {}, onError: (Object error, StackTrace trace) {});
    return write;
  }
}
