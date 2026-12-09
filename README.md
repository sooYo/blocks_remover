# Stack & Match · 叠叠消

Flutter 界面、纯 Dart 规则和 Flutter Scene 3D 棋盘组成的离线叠层消除游戏。拿起未被挡住的牌，在 7 格槽区内连续匹配三张，逐层拆开爱心、方阵等棋盘。

## 核心玩法

- 卡片被更高层卡片覆盖时不可选；移除上层卡片后会立即解锁
- 卡片按点击顺序进入 7 格槽区，仅连续排列在槽尾的三张同类卡片会消除
- 棋盘和槽区同时清空即通关；槽区满或棋盘清空后仍有余牌时进入救援
- 每局提供一次回退和一次清槽机会，再次陷入救援且没有可用道具时失败
- 每张成功消除的卡片基础计 1 分；6 秒内连续完成消除会累积连击倍率
- 深入新解锁的底层路径、一次打开多个分支、在槽区临近满载时完成消除会获得决策加成

连续消除会让槽区从升温进入“渐入佳境”状态，并逐步增强描边、脉冲、粒子与消除反馈。等待超时、进入救援、使用道具或犯错后，连击和热度从头积累。开启“减少动态效果”后保留计分、颜色与文字提示，同时简化位移、脉冲和粒子。

游戏包含 18 个固定关卡，牌数和遮挡深度逐步提高。卡片视觉尺寸在不同关卡间保持稳定，小型牌堆居中显示，不随卡片数量减少而放大。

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

## 工程与发行

规则、积分和奖励判定位于纯 Dart 对局层，界面动画不参与状态提交。关卡与存档均保存在设备本地，应用没有账号、广告、内购、联网排行或服务端依赖，也不收集或上传个人数据。

首发目标为 iPhone 和 iPad，最低支持 iOS 15.0，提供英语和简体中文。提交前需完成静态分析、完整测试、离线首启、横竖屏、VoiceOver、减少动态效果及真机帧时间检查。
