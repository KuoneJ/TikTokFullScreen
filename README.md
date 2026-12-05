# TikTokFullScreen

TikTok 全屏插件：底部导航栏的黑色背景变透明，视频画面铺满整个屏幕，底栏图标还留在上面。

## 效果

- 首页 / 好友页（视频流）：底栏背景透明，视频伸到屏幕底边，图标正常显示、可点。
- 其它页（主页、收件箱等）：底栏保留原样，不受影响。

## 使用

- Always-on：装上即生效，没有开关，没有设置界面，不用设置。
- 安装后重启 TikTok 即可。
- 支持 rootful / rootless / roothide 三种包（见 Releases）。

## 技术说明

做法来自抖音开源插件 DYYY（huami1314/DYYY）的全屏 / 透明逻辑，按本插件的单一目标精简：

- `AWENormalModeTabBar`：藏 `_UIBarBackground` 与等高纯色背景层（DYYY.xm:6599-6875）。
- `AWEDPlayerFeedPlayerViewController` / `AWEDPlayerViewController_Merge`：把 `contentView` 从「父高 - 底栏」拉到父高（DYYY.xm:7857-7989）。
- `AWEFeedTableView`：把表拉到父视图全高（DYYY.xm:7991-8010）。
- `UITabBar`：兜底，万一 TikTok 用标准 tab bar，同样做透明处理。

TikTok 与抖音同源（AWE 框架），类名大概率相同；但 TikTok 没有公开头文件，某类不存在时 Logos 会静默跳过该 hook，属性访问也有 `respondsToSelector:` 保护，不会崩溃。**是否生效必须真机验证**，已知的不确定点：

- TikTok 的视频容器是否真会伸到底栏下面（如果视频本身没伸下去，底栏变透明也还是黑的）。
- TikTok 各版本的类名 / 方法名是否与抖音一致（`status == 2` 表示选中、`contentView` 属性等）。
- 右侧互动栏（点赞 / 评论 / 分享）在画面拉高后位置不变，只是相对新底边上移一点。

## 构建

推送到 `main` 分支后，GitHub Actions 自动打包（macos-26 + Theos），生成三个 `.deb` 与一个 `.dylib`，由 publish-release 工作流发布到 Releases。

## 免责声明

本项目仅供学习、研究与测试使用，严禁用于任何商业用途或违法活动。使用者应自行遵守所在地法律法规及相关平台规则，并自行承担因使用、修改或分发本项目所产生的一切风险与责任。

## 开源协议

基于 [MIT License](LICENSE) 开源。
