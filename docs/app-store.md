# App Store 发行与提审

首版销售方式为免费，平台为 iPhone 和 iPad，店面为美国、加拿大、英国、澳大利亚。项目预填的 Bundle ID 为 `com.yitechstudio.stackmatch`，须由账号所有者在 Apple Developer 和 App Store Connect 核对、注册并绑定签名团队。个人会员可发布，商店显示法定销售商姓名。首次发布前核对产品名称的商店可用性。[Apple Developer Program](https://developer.apple.com/cn/programs/enroll/) · [App Store 提交要求](https://developer.apple.com/news/upcoming-requirements/)

## 商店文案草案

| 项目 | 英文 | 简体中文 |
| --- | --- | --- |
| 名称 | Stack & Match | 叠叠消 |
| 副标题 | A layered tile puzzle | 立体叠层三消 |
| 简介 | Uncover stacks shaped like hearts, squares, and more. Tap an open tile and match three identical tiles in a row. Plan around seven tray slots, use an Undo or Clear Tray when stuck, and clear 18 fixed layouts with escalating challenges. Play offline for free. | 逐层拆开爱心、方阵等立体牌堆。点击可取的牌，在 7 格槽区内连续消除三张相同的牌。遇到卡点时可以回退或清槽，挑战 18 个逐步加深的离线关卡。 |

## Review Notes

Tap **Play** to open Level 1. Select uncovered tiles. Three identical tiles clear when they are consecutive in the seven-slot tray. On a blocking position, the game shows one Undo and one Clear Tray per attempt. Complete each level to unlock the next. The game is playable offline and requires no sign-in or demo credentials. Settings contains language, sound, haptics, reduced-motion controls and the privacy policy.

## 截图与版本

- 截图优先展示首页爱心堆叠、方阵教学局和爱心实战。iPhone 用 6.9 英寸尺寸，iPad 用 13 英寸尺寸。上传前在 App Store Connect 复核具体像素和语言。[截图尺寸参考](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
- 使用团队签名运行 `flutter build ipa --release`，验证 iOS / iPadOS App Store 构建和导出。上传 TestFlight 后，按游戏设计文档完成设备及玩家验收，再从同一构建创建商店版本。[Flutter iOS 发布说明](https://docs.flutter.dev/deployment/ios)
- 首次归档前由 Account Holder 接受最新版 Apple Developer Program License Agreement。当前账号还需为此 Bundle ID 生成可用的 provisioning profile。[Apple Developer 账号](https://developer.apple.com/account/)
- 主分类为 Games，子分类按 Puzzle 选择。根据最终构建填写年龄分级问卷。以实际 Release 包和 SDK 清单核对 App Privacy，当前实现只有本机进度与设置。公开托管隐私政策并提供有效支持 URL，使用账号所有者的审核联系信息。[年龄分级](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/) · [隐私披露](https://developer.apple.com/app-store/app-privacy-details/)
- 核对品牌、素材及上传页面。游戏内提供隐私政策入口，公开页面可采用仓库的双语文案，支持页面由账号所有者提供可访问的联系方式。[审核指南](https://developer.apple.com/app-store/review/guidelines/) · [隐私政策文案](privacy-policy.md)
