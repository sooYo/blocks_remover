//  game_text.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'package:flutter/widgets.dart';

import '../models/block.dart';
import '../models/level.dart';

/// Player-facing strings for English and Simplified Chinese.
class GameText {
  const GameText(this.isChinese);

  static GameText of(BuildContext context) =>
      GameText(Localizations.localeOf(context).languageCode == 'zh');

  final bool isChinese;

  String say(String english, String chinese) => isChinese ? chinese : english;
  String get title => say('Stack & Match', '叠叠消');
  String level(int id) => say('Level $id', '第 $id 关');

  String chapter(int index) => switch (index) {
    0 => say('First layers', '初识叠层'),
    1 => say('Hidden paths', '层间小径'),
    _ => say('Deep stacks', '层叠迷阵'),
  };

  String shape(BoardShape shape) => switch (shape) {
    BoardShape.square => say('Square', '方阵'),
    BoardShape.heart => say('Heart', '爱心'),
    BoardShape.diamond => say('Diamond', '菱形'),
    BoardShape.ring => say('Ring', '圆环'),
    BoardShape.cross => say('Cross', '十字'),
    BoardShape.steps => say('Steps', '阶梯'),
  };

  String tile(Block type) => switch (type) {
    Block.bull => say('Paw', '爪印'),
    Block.chair => say('Chair', '椅子'),
    Block.donut => say('Donut', '甜甜圈'),
    Block.ghost => say('Smile', '笑脸'),
    Block.hamburger => say('Burger', '汉堡'),
    Block.kettle => say('Cup', '杯子'),
    Block.medicineKit => say('First aid', '急救箱'),
    Block.motorcycle => say('Motorcycle', '摩托车'),
    Block.pliers => say('Scissors', '剪刀'),
    Block.rooster => say('Egg', '鸡蛋'),
    Block.shovel => say('Flower', '花朵'),
    Block.spanner => say('Wrench', '扳手'),
    Block.vehicle => say('Car', '汽车'),
  };
}
