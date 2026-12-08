//  tile_style.dart
//  Stack & Match
//
//  Created by Sooyo on 2026/12/08.
//  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

import 'package:material_ui/material_ui.dart';

import '../models/block.dart';

/// The same symbols and colors appear on the board, in the tray, and in flight.
class TileStyle {
  const TileStyle(this.icon, this.ink, this.tint);

  final IconData icon;
  final Color ink;
  final Color tint;
}

const tileStyles = {
  Block.bull: TileStyle(
    Icons.pets_rounded,
    Color(0xff8c481e),
    Color(0xfff5d9a6),
  ),
  Block.chair: TileStyle(
    Icons.chair_rounded,
    Color(0xff6354a2),
    Color(0xffe6dcff),
  ),
  Block.donut: TileStyle(
    Icons.donut_small_rounded,
    Color(0xffa14168),
    Color(0xfff6c9da),
  ),
  Block.ghost: TileStyle(
    Icons.sentiment_very_satisfied_rounded,
    Color(0xff4b478d),
    Color(0xffd6ceff),
  ),
  Block.hamburger: TileStyle(
    Icons.lunch_dining_rounded,
    Color(0xffa3512e),
    Color(0xffffd6ab),
  ),
  Block.kettle: TileStyle(
    Icons.emoji_food_beverage_rounded,
    Color(0xff913344),
    Color(0xfff6bdc0),
  ),
  Block.medicineKit: TileStyle(
    Icons.medical_services_rounded,
    Color(0xffa2304f),
    Color(0xffffcfdf),
  ),
  Block.motorcycle: TileStyle(
    Icons.two_wheeler_rounded,
    Color(0xff4257a1),
    Color(0xffccd9ff),
  ),
  Block.pliers: TileStyle(
    Icons.content_cut_rounded,
    Color(0xff346675),
    Color(0xffc3e6e9),
  ),
  Block.rooster: TileStyle(
    Icons.egg_alt_rounded,
    Color(0xff9c5a19),
    Color(0xffffe7a4),
  ),
  Block.shovel: TileStyle(
    Icons.yard_rounded,
    Color(0xff356646),
    Color(0xffcfeac0),
  ),
  Block.spanner: TileStyle(
    Icons.build_rounded,
    Color(0xff446586),
    Color(0xffcce4f4),
  ),
  Block.vehicle: TileStyle(
    Icons.directions_car_filled_rounded,
    Color(0xff276b57),
    Color(0xffc3ecdb),
  ),
};

class TileToken extends StatelessWidget {
  const TileToken(this.type, {super.key});

  final Block type;

  @override
  Widget build(BuildContext context) {
    final style = tileStyles[type]!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xfff8f2e7),
        borderRadius: BorderRadius.circular(9),
        border: const Border(
          bottom: BorderSide(color: Color(0xffb7a6bf), width: 3),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: Container(
            width: constraints.biggest.shortestSide * .74,
            height: constraints.biggest.shortestSide * .74,
            decoration: BoxDecoration(
              color: style.tint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              style.icon,
              size: constraints.biggest.shortestSide * .49,
              color: style.ink,
            ),
          ),
        ),
      ),
    );
  }
}
