//
//  TikTokFullScreen.xm
//
//  TikTok 全屏：底部导航栏背景透明，视频铺满全屏，图标保留。
//  Always-on：无开关、无设置界面、无设置入口注入。
//
//  技术来源：抖音开源插件 DYYY (huami1314/DYYY) 的全屏 / 透明做法
//  （DYYY.xm），按本插件的单一目标精简，只保留与“底栏透明 + 视频
//  铺满”相关的部分：
//  - AWENormalModeTabBar：藏 _UIBarBackground 与等高纯色背景层，
//    只在首页 / 好友页生效，按钮本身不动（DYYY.xm:6599-6875）。
//  - AWEDPlayerFeedPlayerViewController / AWEDPlayerViewController_Merge：
//    把 contentView 从「父高 - 底栏」拉到父高（DYYY.xm:7857-7989）。
//  - AWEFeedTableView：把表拉到父视图全高（DYYY.xm:7991-8010）。
//  - UITabBar：兜底，万一 TikTok 用标准 tab bar，同样做透明处理。
//
//  TikTok 与抖音同源（AWE 框架），类名大概率相同；若某类在 TikTok
//  里不存在，Logos 会静默跳过该 hook；属性访问都有
//  respondsToSelector: 保护，不会崩溃。是否生效必须真机验证。
//

#import "TikTokFullScreen.h"

// 底栏高度（DYYY.xm:38-39）：由 AWENormalModeTabBar 实测得到。
static CGFloat TFSOriginalTabBarHeight = -1;
static CGFloat TFSCurrentTabBarHeight = -1;

static UIWindow *TFSKeyWindow(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (app.keyWindow) return app.keyWindow;
    for (UIScene *scene in app.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *win in ((UIWindowScene *)scene).windows) {
                if (win.isKeyWindow) return win;
            }
        }
    }
    return nil;
}

// 当前底栏高度；未实测到时用 49 + 底部安全区估算（DYYY 的 fallback）。
static CGFloat TFSTabBarHeight(void) {
    if (TFSCurrentTabBarHeight > 0) return TFSCurrentTabBarHeight;
    if (TFSOriginalTabBarHeight > 0) return TFSOriginalTabBarHeight;
    UIWindow *w = TFSKeyWindow();
    if (w) return 49.0 + w.safeAreaInsets.bottom;
    return 0;
}

// 当前是不是视频流页（首页 / 好友）。DYYY 用按钮 status == 2 表示选中，
// 再看 accessibilityLabel（DYYY.xm:6746-6760）；TikTok 中文里好友页叫
// “好友”不是“朋友”，所以两个都匹配，英文也顺带匹配。
static BOOL TFSIsFeedTabSelected(NSArray<UIView *> *buttons, Class generalButtonClass) {
    for (UIView *subview in buttons) {
        if (!generalButtonClass || ![subview isKindOfClass:generalButtonClass]) continue;
        AWENormalModeTabBarGeneralButton *button = (AWENormalModeTabBarGeneralButton *)subview;
        NSInteger status = -1;
        if ([button respondsToSelector:@selector(status)]) status = button.status;
        if (status == 2) {
            NSString *label = subview.accessibilityLabel ?: @"";
            if ([label isEqualToString:@"首页"] || [label isEqualToString:@"Home"] ||
                [label containsString:@"好友"] || [label containsString:@"朋友"] ||
                [label isEqualToString:@"Friends"]) {
                return YES;
            }
            return NO;
        }
    }
    return NO;
}

// 把 contentView 从「父高 - 底栏」拉到父高（DYYY.xm:7861-7875）。
static void TFSStretchContentViewToFullHeight(UIView *contentView) {
    if (!contentView || !contentView.superview) return;
    CGFloat tabH = TFSTabBarHeight();
    if (tabH <= 0) return;
    CGRect frame = contentView.frame;
    CGFloat parentHeight = contentView.superview.frame.size.height;
    if (fabs(frame.size.height - (parentHeight - tabH)) < 0.5) {
        frame.size.height = parentHeight;
        contentView.frame = frame;
    } else if (fabs(frame.size.height - (parentHeight - tabH * 2)) < 0.5) {
        frame.size.height = parentHeight - tabH;
        contentView.frame = frame;
    }
}

#pragma mark - AWENormalModeTabBar

%hook AWENormalModeTabBar

%new
- (void)tfs_initializeOriginalTabBarHeight {
    if (TFSOriginalTabBarHeight > 0) {
        if (TFSCurrentTabBarHeight <= 0) TFSCurrentTabBarHeight = TFSOriginalTabBarHeight;
        return;
    }
    UIWindow *targetWindow = self.window ?: TFSKeyWindow();
    if (self.frame.size.height >= 30) {
        TFSOriginalTabBarHeight = self.frame.size.height;
    } else if (targetWindow) {
        TFSOriginalTabBarHeight = 49 + targetWindow.safeAreaInsets.bottom;
    }
    if (TFSOriginalTabBarHeight > 0) TFSCurrentTabBarHeight = TFSOriginalTabBarHeight;
}

%new
- (void)tfs_applyTabBarTransparency {
    static Class barBackgroundClass = nil;
    static Class generalButtonClass = nil;
    static Class plusButtonClass = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      barBackgroundClass = NSClassFromString(@"_UIBarBackground");
      generalButtonClass = NSClassFromString(@"AWENormalModeTabBarGeneralButton");
      plusButtonClass = NSClassFromString(@"AWENormalModeTabBarGeneralPlusButton");
    });

    // 只有视频流页才藏背景；其它页保留底色，保证图标可读。
    BOOL feedTabSelected = TFSIsFeedTabSelected(self.subviews, generalButtonClass);

    // 皮肤容器：全屏时一直藏（DYYY.xm:6738-6740）。
    if ([self respondsToSelector:@selector(skinContainerView)]) {
        UIView *skin = self.skinContainerView;
        if (skin) skin.hidden = YES;
    }

    for (UIView *subview in self.subviews) {
        // 跳过底栏按钮本身：图标要留着。
        if ((generalButtonClass && [subview isKindOfClass:generalButtonClass]) ||
            (plusButtonClass && [subview isKindOfClass:plusButtonClass])) {
            continue;
        }
        // 藏底栏背景：_UIBarBackground，或与底栏等高的纯色 UIView（DYYY.xm:6839）。
        BOOL isBackground = (barBackgroundClass && [subview isKindOfClass:barBackgroundClass]) ||
                            ([subview isMemberOfClass:[UIView class]] && TFSOriginalTabBarHeight > 0 &&
                             fabs(subview.frame.size.height - TFSCurrentTabBarHeight) < 0.1);
        if (isBackground) subview.hidden = feedTabSelected;
        // 藏细分割线（高 < 1pt、宽 > 300pt，DYYY.xm:6843-6845）。
        if (subview.frame.size.height > 0 && subview.frame.size.height < 1 && subview.frame.size.width > 300) {
            subview.hidden = YES;
        }
    }
}

- (void)didMoveToWindow {
    %orig;
    if (self.window) [self tfs_initializeOriginalTabBarHeight];
}

- (void)layoutSubviews {
    %orig;
    if (TFSOriginalTabBarHeight <= 0) [self tfs_initializeOriginalTabBarHeight];
    if (TFSCurrentTabBarHeight <= 0) TFSCurrentTabBarHeight = TFSOriginalTabBarHeight;
    [self tfs_applyTabBarTransparency];
}

- (void)setHidden:(BOOL)hidden {
    %orig(hidden);
    [self tfs_applyTabBarTransparency];
}

%end

#pragma mark - Feed stretch (video extends under the tab bar)

%hook AWEDPlayerFeedPlayerViewController

- (void)viewDidLayoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(contentView)]) {
        TFSStretchContentViewToFullHeight(self.contentView);
    }
}

%end

%hook AWEDPlayerViewController_Merge

- (void)viewDidLayoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(contentView)]) {
        TFSStretchContentViewToFullHeight(self.contentView);
    }
}

%end

%hook AWEFeedTableView

- (void)layoutSubviews {
    %orig;
    if (self.superview) {
        CGRect frame = self.frame;
        frame.size.height = self.superview.frame.size.height;
        self.frame = frame;
    }
}

%end

#pragma mark - UITabBar fallback

%hook UITabBar

%new
- (void)tfs_makeTransparent {
    if (!self.window) return;
    // 只处理贴着屏幕底边的主底栏，避免误伤其它页面的 tab bar。
    CGRect inWindow = [self convertRect:self.bounds toView:self.window];
    CGFloat screenH = [UIScreen mainScreen].bounds.size.height;
    if (fabs(CGRectGetMaxY(inWindow) - screenH) > 2.0) return;
    // 只在视频流页透明，其它页保留底色。
    NSString *title = self.selectedItem.title ?: @"";
    BOOL feedTab = [title isEqualToString:@"首页"] || [title isEqualToString:@"Home"] ||
                   [title containsString:@"好友"] || [title containsString:@"朋友"] ||
                   [title isEqualToString:@"Friends"];
    if (!feedTab) return;
    self.backgroundImage = [UIImage new];
    self.shadowImage = [UIImage new];
    self.backgroundColor = [UIColor clearColor];
    self.translucent = YES;
    self.opaque = NO;
    Class bgClass = NSClassFromString(@"_UIBarBackground");
    for (UIView *sub in self.subviews) {
        if (bgClass && [sub isKindOfClass:bgClass]) sub.hidden = YES;
    }
}

- (void)layoutSubviews {
    %orig;
    [self tfs_makeTransparent];
}

- (void)didMoveToWindow {
    %orig;
    [self tfs_makeTransparent];
}

%end
