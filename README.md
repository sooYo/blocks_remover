# Stack & Match · 叠叠消

Flutter 界面、纯 Dart 规则和 Flutter Scene 3D 棋盘组成的离线叠层消除游戏。拿起未被挡住的牌，在 7 格槽区内连续匹配三张，逐层拆开爱心、方阵等棋盘。

## 本地运行

使用 Flutter 3.50.2、Dart 3.14.2 和 Xcode 27.2 验证。iOS 最低版本为 15.0。

```sh
flutter pub get
flutter run -d <device-id>
flutter analyze
flutter test
```

关卡随包分发。修改布局后重新生成并运行测试。

```sh
dart run tool/build_levels.dart
flutter test test/level_content_test.dart
```

设备端流程和截屏可通过同一个入口执行。

```sh
flutter drive -d <device-id> --driver=test_driver/storefront_driver.dart \
  --target=integration_test/device_flow_test.dart \
  --dart-define=STOREFRONT_SCREENSHOTS=true
```

默认截图目录为 `build/screenshots`，也可通过环境变量 `STACK_SCREENSHOTS` 指定。

## 3D 卡片模型

在 Blender 打开 [ceramic_tile.blend](assets/models/ceramic_tile.blend) 编辑牌体，导出为 [ceramic_tile.glb](assets/models/ceramic_tile.glb)。也可以用源脚本重建两个文件。

```sh
blender --background --factory-startup --python tool/build_tile_model.py
```

单位为一格牌宽。当前 GLB 的宽、深均为 0.94，高为 0.24，原点在底面中心。调整外形时保留牌面 UV，改变尺寸时同步更新 Dart 棋盘的取景和层距。

- [游戏设计与验收](docs/game-design.md)
- [App Store 发行与提审资料](docs/app-store.md)
- [隐私政策文案](docs/privacy-policy.md)
