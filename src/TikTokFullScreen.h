//
//  TikTokFullScreen.h — minimal interface stubs.
//
//  Only the classes / properties this tweak touches, verified against
//  DYYY's AwemeHeaders.h (huami1314/DYYY, open source). TikTok ships no
//  public headers; Logos %hook silently skips any class that is absent,
//  and every property access below is guarded with respondsToSelector:,
//  so a renamed / missing class only disables that hook — it never crashes.
//

#import <UIKit/UIKit.h>

// DYYY AwemeHeaders.h:229 — AWENormalModeTabBarGeneralButton : UIButton,
// @property(nonatomic) NSInteger status; (status == 2 means selected).
@interface AWENormalModeTabBarGeneralButton : UIButton
@property (nonatomic) NSInteger status;
@end

// DYYY AwemeHeaders.h:1378 — AWENormalModeTabBarGeneralPlusButton : UIView.
@interface AWENormalModeTabBarGeneralPlusButton : UIView
@end

// DYYY AwemeHeaders.h:412 — AWENormalModeTabBar : UIView,
// @property(retain, nonatomic) AWETabBarSkinContainerView *skinContainerView;
// (declared here as UIView * — only .hidden is used, and the access is
// guarded with respondsToSelector:).
@interface AWENormalModeTabBar : UIView
@property (nonatomic, strong) UIView *skinContainerView;
- (void)tfs_initializeOriginalTabBarHeight;
- (void)tfs_applyTabBarTransparency;
@end

// DYYY AwemeHeaders.h:1230 — AWEDPlayerFeedPlayerViewController : UIViewController,
// @property(nonatomic) UIView *contentView;
@interface AWEDPlayerFeedPlayerViewController : UIViewController
@property (nonatomic) UIView *contentView;
@end

// DYYY AwemeHeaders.h:1235 — AWEDPlayerViewController_Merge : UIViewController,
// @property(nonatomic) UIView *contentView;
@interface AWEDPlayerViewController_Merge : UIViewController
@property (nonatomic) UIView *contentView;
@end

// DYYY AwemeHeaders.h:433 — AWEFeedTableView : UIView.
@interface AWEFeedTableView : UIView
@end

// 0.1.1：TikTok 里确认存在的 feed 控制器（BandarHL/BHTikTok、
// raulsaeed/BHTikTokPlusPlus、tuxi/TikTok-Tweaks 三份公开头文件
// 都有；BHTikTok++ hook 过 AWENewFeedTableViewController，
// tuxi hook 过它和 AWEFeedContainerViewController）。
@interface AWENewFeedTableViewController : UIViewController
@end

@interface AWEFeedContainerViewController : UIViewController
@end

@interface UITabBar (TikTokFullScreen)
- (void)tfs_makeTransparent;
@end
