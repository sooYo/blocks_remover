# Stack & Match

An offline 3D tile-matching puzzle built with Flutter, Flutter Scene, and a pure Dart game engine. Pick uncovered tiles, match sets of three in a seven-slot tray, and work your way through square, heart, and other layered boards.

## Screenshots

<p align="center">
  <img src="assets/screenshots/home.png" width="30%" alt="Stack & Match home screen" />
  <img src="assets/screenshots/first-layers.png" width="30%" alt="Level 1: the square tutorial board" />
  <img src="assets/screenshots/deep-stacks.png" width="30%" alt="Level 18: a deep, heart-shaped stack" />
</p>

Home screen, Level 1, and Level 18, captured from the game on an iPhone simulator.

## How to play

- Tap uncovered tiles to add them to the tray in order. Three identical tiles in a row at the end of the tray clear together.
- Clear both the board and the tray to win. If the tray fills up or the board runs out of tiles while the tray still holds some, use Undo or Clear Tray to keep playing. Each tool is available once per round.
- Every cleared tile earns one base point. Match again within six seconds to build your combo. Working into a newly uncovered layer, opening up several paths, or matching with a nearly full tray can earn bonus points.

Consecutive matches light up the tray and intensify the particle effects. The combo resets when the timer expires or the round enters rescue mode. Reduce Motion simplifies movement and effects while keeping score and visual feedback.

The game has 18 fixed levels. Later levels add more tiles and deeper stacks. Smaller stacks stay centered, and tile size stays consistent between levels.

## Local development

The project was verified with Flutter 3.50.2, Dart 3.14.2, and Xcode 27.2. It requires iOS 15.0 or later.

```sh
flutter pub get
flutter run -d <device-id>
flutter analyze
flutter test
```

Level data is bundled with the app. Regenerate it and run the level tests after changing a layout.

```sh
dart run tool/build_levels.dart
flutter test test/level_content_test.dart
```

Use the integration driver to run the device flow with screenshot capture enabled.

```sh
flutter drive -d <device-id> --driver=test_driver/storefront_driver.dart \
  --target=integration_test/device_flow_test.dart \
  --dart-define=STOREFRONT_SCREENSHOTS=true
```

Screenshots are written to `build/screenshots` by default. Set the `STACK_SCREENSHOTS` environment variable to choose another output directory.

## 3D tile model

Edit the tile in Blender and export it as GLB. Both files can also be regenerated with the script below. [Blender source](assets/models/ceramic_tile.blend) · [GLB model](assets/models/ceramic_tile.glb)

```sh
blender --background --factory-startup --python tool/build_tile_model.py
```

One model unit equals one logical tile width. The GLB measures 0.94 × 0.94 × 0.24 units (width × depth × height), with the origin at the center of the base. Preserve the face UVs when editing the shape. Update the Dart camera framing and layer spacing if the dimensions change.

## Architecture and privacy

The pure Dart session layer applies game rules, scoring, and bonuses independently of UI animations. Levels and saved progress stay on the device. The app has no accounts, ads, in-app purchases, online leaderboards, or server dependency. It does not collect or upload personal data.
