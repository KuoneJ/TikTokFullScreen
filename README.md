# TikTokFullScreen

TikTok 全屏插件：底部导航栏的黑色背景变透明，视频画面铺满整个屏幕，底栏图标还留在上面。

## 效果

- 首页 / 好友页（视频流）：底栏背景透明，视频伸到屏幕底边，图标正常显示、可点。
- 其它页（主页、收件箱等）：底栏保留原样，不受影响。

## 使用

- Always-on：装上即生效，没有开关，没有设置界面，不用设置。
- 安装后重启 TikTok 即可。
- 支持 rootful / rootless / roothide 三种包（见 Releases），也可以直接用 `TikTokFullScreen.dylib` 注入（非越狱用户用这个）。

## 0.1.1 改了什么

0.1.0 在真机上完全没效果：底栏还是纯黑，视频也没伸下去。原因是 0.1.0 用的抖音类名（`AWENormalModeTabBar`、`AWEDPlayerFeedPlayerViewController`、`AWEDPlayerViewController_Merge`）在 TikTok 里根本不存在——查了三份公开 TikTok 头文件（BandarHL/BHTikTok、raulsaeed/BHTikTokPlusPlus、tuxi/TikTok-Tweaks），里面没有任何 TabBar 类，这几个 hook 全都静默跳过了，等于什么都没干。

0.1.1 改成与类名无关的办法：

- 用 TikTok 里确认存在的 feed 控制器（`AWENewFeedTableViewController`、`AWEFeedContainerViewController`，三份头文件都有）触发。
- 在 key window 里按运行时特征找底栏：满宽、贴着屏幕底边、高约 40–130pt，并且里面至少有两个底栏文字（首页 / 好友 / 收件箱 / 主页，或 Home / Friends / Inbox / Profile），或一个标签加中间的 + 号。键盘和底部弹窗不会同时满足这些条件。
- 找到后只藏它的不透明背景层（`_UIBarBackground`、毛玻璃、全尺寸纯色层、细分割线），按钮和文字一个不动；底栏自己的背景也设成透明。找到的底栏会缓存，之后不再全树遍历。
- 离开视频流（去主页、收件箱等）时把底栏恢复原样，避免透明底栏在浅色页面上看不清图标。
- 视频拉伸也加了个尽力而为的兜底：把 feed 的 view 和其中最大的表拉到全高。

0.1.0 的 hook 全部保留——万一哪个 TikTok 版本里那些类存在，还能起作用。

## 还不确定的地方

- **视频是否真伸到底栏下面**：这是最大的未知。TikTok 的 cell 高度可能是按旧高度缓存的，拉表不一定能让视频伸下去。如果 0.1.1 装上后底栏透了、但下面还是黑的，说明视频本身没伸下去，需要在真机上用 FLEX 之类工具找到 TikTok 真正的播放器容器类再修。
- **底栏标签是不是文字**：如果 TikTok 的底栏标签是图片而不是文字（或没有 accessibilityLabel），按文字找底栏会失败；+ 号按钮是第二信号，但也可能不够。同样需要真机验证。
- 右侧互动栏（点赞 / 评论 / 分享）在画面拉高后位置不变，只是相对新底边上移一点。

## 技术说明

做法来自抖音开源插件 DYYY（huami1314/DYYY）的全屏 / 透明逻辑，按本插件的单一目标精简，再按 TikTok 的实际情况改过：

- `AWENormalModeTabBar`：藏 `_UIBarBackground` 与等高纯色背景层（DYYY.xm:6599-6875）。**在 TikTok 里大概率不存在，仅作保留。**
- `AWEDPlayerFeedPlayerViewController` / `AWEDPlayerViewController_Merge`：把 `contentView` 从「父高 - 底栏」拉到父高（DYYY.xm:7857-7989）。**在 TikTok 里大概率不存在，仅作保留。**
- `AWEFeedTableView`：把表拉到父视图全高（DYYY.xm:7991-8010）。
- `UITabBar`：兜底，万一 TikTok 用标准 tab bar，同样做透明处理。
- **0.1.1 新增**：与类名无关的底栏查找——从确认存在的 `AWENewFeedTableViewController` / `AWEFeedContainerViewController` 触发，在 key window 里按几何形状（满宽、贴底、底栏高度）+ 底栏文字找到底栏，藏掉其不透明背景层；离开视频流时恢复。见上面 0.1.1 一节。

TikTok 与抖音同源（AWE 框架），但类名并不通用；某类不存在时 Logos 会静默跳过该 hook，属性访问也有 `respondsToSelector:` 保护，不会崩溃。**是否生效必须真机验证**，已知的不确定点见上面 0.1.1 一节。

## 构建

推送到 `main` 分支后，GitHub Actions 自动打包（macos-26 + Theos），生成三个 `.deb` 与一个 `.dylib`，由 publish-release 工作流发布到 Releases。

## 免责声明

本项目仅供学习、研究与测试使用，严禁用于任何商业用途或违法活动。使用者应自行遵守所在地法律法规及相关平台规则，并自行承担因使用、修改或分发本项目所产生的一切风险与责任。

## 开源协议

基于 [MIT License](LICENSE) 开源。
