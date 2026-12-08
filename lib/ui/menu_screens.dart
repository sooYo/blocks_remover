//  menu_screens.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'package:material_ui/material_ui.dart';

import '../game/progress.dart';
import '../models/level.dart';
import 'board_view.dart';
import 'game_text.dart';
import 'palette.dart';

/// Home, level selection, and settings share the same player progress.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.preview,
    required this.completed,
    required this.total,
    required this.canContinue,
    required this.onPlay,
    required this.onLevels,
    required this.onSettings,
  });

  final Level preview;
  final int completed;
  final int total;
  final bool canContinue;
  final VoidCallback onPlay;
  final VoidCallback onLevels;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final text = GameText.of(context);
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                final artwork = ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Palette.line),
                    ),
                    child: ExcludeSemantics(
                      child: AspectRatio(
                        aspectRatio: wide ? 1.18 : 1.4,
                        child: BoardView(level: preview),
                      ),
                    ),
                  ),
                );
                final copy = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      text.title,
                      style: text.isChinese
                          ? theme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: .5,
                            )
                          : theme.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      text.say(
                        'Match three. Uncover the stack.',
                        '连续消除三张牌，逐层揭开牌堆。',
                      ),
                      style: theme.bodyLarge?.copyWith(color: Palette.muted),
                    ),
                  ],
                );
                final actions = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: onPlay,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        canContinue
                            ? text.say('Continue', '继续游戏')
                            : text.say('Play', '开始游戏'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: onLevels,
                      icon: const Icon(Icons.grid_view_rounded),
                      label: Text(text.say('Levels', '选择关卡')),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      text.say(
                        '$completed of $total levels cleared',
                        '已完成 $completed / $total 关',
                      ),
                      textAlign: TextAlign.center,
                      style: theme.bodySmall?.copyWith(color: Palette.muted),
                    ),
                  ],
                );
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 28 : 20,
                    8,
                    wide ? 28 : 20,
                    20,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 28).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton.filledTonal(
                            tooltip: text.say('Settings', '设置'),
                            onPressed: onSettings,
                            icon: const Icon(Icons.settings_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (wide)
                          Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    copy,
                                    const SizedBox(height: 26),
                                    actions,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 32),
                              Expanded(flex: 6, child: artwork),
                            ],
                          )
                        else ...[
                          copy,
                          const SizedBox(height: 22),
                          artwork,
                          const SizedBox(height: 22),
                          actions,
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class LevelsScreen extends StatelessWidget {
  const LevelsScreen({
    super.key,
    required this.levels,
    required this.completed,
    required this.onSelect,
    required this.onBack,
  });

  final List<Level> levels;
  final int completed;
  final ValueChanged<Level> onSelect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final text = GameText.of(context);
    return _MenuPage(
      title: text.say('Levels', '选择关卡'),
      onBack: onBack,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 640 ? 6 : 3;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var chapter = 0; chapter < 3; chapter++) ...[
                Text(
                  text.chapter(chapter),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: columns,
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                  childAspectRatio:
                      MediaQuery.textScalerOf(context).scale(14) > 18
                      ? 1
                      : 1.24,
                  children: [
                    for (final level in levels.where(
                      (level) => level.chapter == chapter,
                    ))
                      _level(context, text, level),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _level(BuildContext context, GameText text, Level level) {
    final isComplete = level.id <= completed;
    final isLocked = level.id > completed + 1;
    final color = isComplete
        ? Palette.success
        : (isLocked ? Palette.muted : Palette.accent);
    return Semantics(
      label:
          '${text.level(level.id)}, ${isComplete ? text.say('Cleared', '已通过') : (isLocked ? text.say('Locked', '未解锁') : text.shape(level.shape))}',
      button: true,
      enabled: !isLocked,
      onTap: isLocked ? null : () => onSelect(level),
      excludeSemantics: true,
      child: Material(
        color: isLocked ? Palette.surface : Palette.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isLocked ? Palette.line : color.withValues(alpha: .36),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isLocked ? null : () => onSelect(level),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isComplete
                          ? Icons.check_circle_outline_rounded
                          : (isLocked
                                ? Icons.lock_outline_rounded
                                : Icons.play_circle_outline_rounded),
                      size: 15,
                      color: color,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${level.id}',
                      style: TextStyle(
                        color: color,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Flexible(
                  child: Text(
                    text.shape(level.shape),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.onBack,
  });

  final PlayerSettings settings;
  final ValueChanged<PlayerSettings> onChanged;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final text = GameText.of(context);
    return _MenuPage(
      title: text.say('Settings', '设置'),
      onBack: onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(text.say('Sound effects', '音效')),
                  value: settings.sound,
                  onChanged: (value) =>
                      onChanged(settings.copyWith(sound: value)),
                ),
                SwitchListTile(
                  title: Text(text.say('Haptics', '触感反馈')),
                  value: settings.haptics,
                  onChanged: (value) =>
                      onChanged(settings.copyWith(haptics: value)),
                ),
                SwitchListTile(
                  title: Text(text.say('Reduce motion', '减少动态效果')),
                  subtitle: Text(
                    text.say(
                      'Uses less movement when moving and matching tiles.',
                      '简化取牌与消除动效。',
                    ),
                  ),
                  value: settings.reduceMotion,
                  onChanged: (value) =>
                      onChanged(settings.copyWith(reduceMotion: value)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: DropdownMenu<GameLanguage>(
              expandedInsets: EdgeInsets.zero,
              key: ValueKey(settings.language),
              initialSelection: settings.language,
              label: Text(text.say('Language', '语言')),
              dropdownMenuEntries: [
                DropdownMenuEntry(
                  value: GameLanguage.system,
                  label: text.say('System default', '跟随系统'),
                ),
                const DropdownMenuEntry(
                  value: GameLanguage.english,
                  label: 'English',
                ),
                const DropdownMenuEntry(
                  value: GameLanguage.chinese,
                  label: '简体中文',
                ),
              ],
              onSelected: (value) {
                if (value != null) {
                  onChanged(settings.copyWith(language: value));
                }
              },
            ),
          ),
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(text.say('Privacy policy', '隐私政策')),
                content: Text(
                  text.say(
                    'Stack & Match does not collect or share personal data. The app stores progress and preferences locally. You can delete its local data by removing the app from your device.',
                    '叠叠消不会收集或共享个人数据。游戏进度和偏好仅保存在本机。你可以通过删除应用清除本机数据。',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      MaterialLocalizations.of(context).closeButtonLabel,
                    ),
                  ),
                ],
              ),
            ),
            child: Text(text.say('Privacy policy', '隐私政策')),
          ),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: text.title,
              applicationVersion: '1.0.0',
            ),
            child: Text(text.say('Open-source licenses', '开源许可')),
          ),
        ],
      ),
    );
  }
}

class _MenuPage extends StatelessWidget {
  const _MenuPage({
    required this.title,
    required this.onBack,
    required this.child,
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onBack();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: onBack,
        ),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 830),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}
