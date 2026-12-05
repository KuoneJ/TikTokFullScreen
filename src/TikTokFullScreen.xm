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
//  0.1.1（2026-12-05）：0.1.0 在真机上完全没效果。查了三份公开
//  TikTok 头文件（BandarHL/BHTikTok、raulsaeed/BHTikTokPlusPlus、
//  tuxi/TikTok-Tweaks），里面根本没有 AWENormalModeTabBar、
//  AWEDPlayerFeedPlayerViewController、AWEDPlayerViewController_Merge，
//  也没有任何 TabBar 类——抖音那套类名在 TikTok 里大概率不存在，
//  所以 0.1.0 的 hook 全都静默跳过了。0.1.1 增加与类名无关的兜底：
//  用 TikTok 里确认存在的 AWENewFeedTableViewController /
//  AWEFeedContainerViewController 触发，在 key window 里按几何形状
//  （满宽、贴底、底栏高度）+ 底栏文字（首页/好友/收件箱/主页）
//  找到底栏，再把它的不透明背景层藏掉。原有 0.1.0 的 hook 全部保留。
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

#pragma mark - 0.1.1: class-name-independent bottom-bar finder
//
// 0.1.0 在真机上完全没效果，原因是上面那套抖音类名在 TikTok 里
// 不存在。确认存在的 TikTok feed 类（三个公开头文件都有）：
// AWENewFeedTableViewController、AWEFeedContainerViewController、
// AWEFeedCellViewController、AWEPlayVideoPlayerController。
// 所以 0.1.1 不再靠类名找底栏：从这两个确认存在的 feed 控制器
// 触发，在 key window 里按几何形状 + 底栏文字把底栏找出来。
//
// 底栏的运行时特征（以用户截图为准，iPhone 14 Pro Max）：
// 满宽、贴着屏幕底边、高约 83-103pt（49pt 底栏 + 底部安全区），
// 里面有 首页 / 好友 / 收件箱 / 主页 四个文字标签和中间的 + 号。
// 键盘、底部弹窗都不同时满足“满宽 + 贴底 + 底栏高度 + 两个以上
// 底栏文字”，所以不会误认。
//
// 找到后只藏它的不透明背景层（_UIBarBackground、毛玻璃、全尺寸
// 纯色层、细分割线），按钮和文字一个不动；底栏自己的
// backgroundColor 也设成透明。找到的底栏用 __weak 缓存，
// 之后每次布局只做一次便宜的复查，不再全树遍历。

static __weak UIView *TFSFoundTabBar = nil;
static UIColor *TFSTabBarOriginalBackgroundColor = nil;
static BOOL TFSTabBarOriginalOpaque = YES;
static NSHashTable<UIView *> *TFSHiddenBackgroundViews = nil;
static NSTimeInterval TFSLastBarSearchTime = 0;

// 底栏文字。中文标签很独特，用包含匹配；英文标签短，用不区分
// 大小写的精确匹配，避免 "Me" 误 match 到 "Message" 之类。
static BOOL TFSStringIsTabLabel(NSString *s) {
    if (!s || s.length == 0) return NO;
    static NSArray<NSString *> *chineseLabels = nil;
    static NSArray<NSString *> *englishLabels = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        chineseLabels = @[@"首页", @"好友", @"朋友", @"收件箱", @"主页"];
        englishLabels = @[@"home", @"friends", @"inbox", @"profile", @"me"];
    });
    for (NSString *label in chineseLabels) {
        if ([s containsString:label]) return YES;
    }
    NSString *lower = [s lowercaseString];
    for (NSString *label in englishLabels) {
        if ([lower isEqualToString:label]) return YES;
    }
    return NO;
}

// 一个 view 暴露的文字：UILabel 的 text、UIButton 的标题、
// accessibilityLabel / accessibilityIdentifier。任意一个是底栏
// 标签即返回 YES。
static BOOL TFSViewExposesTabLabel(UIView *view) {
    if ([view isKindOfClass:[UILabel class]]) {
        if (TFSStringIsTabLabel(((UILabel *)view).text)) return YES;
    }
    if ([view isKindOfClass:[UIButton class]]) {
        UIButton *button = (UIButton *)view;
        if (TFSStringIsTabLabel(button.currentTitle)) return YES;
        if (TFSStringIsTabLabel(button.titleLabel.text)) return YES;
    }
    if (TFSStringIsTabLabel(view.accessibilityLabel)) return YES;
    if (TFSStringIsTabLabel(view.accessibilityIdentifier)) return YES;
    return NO;
}

// 在子树里数底栏标签，找到 maxCount 个就提前停（省时间）。
// 既用来确认底栏（>= 2 个标签），也用来保护按钮（含标签的
// view 绝对不能被藏掉）。
static NSInteger TFSCountTabLabelsInSubtree(UIView *view, NSInteger maxCount) {
    if (!view || maxCount <= 0) return 0;
    NSInteger count = TFSViewExposesTabLabel(view) ? 1 : 0;
    if (count >= maxCount) return count;
    for (UIView *sub in view.subviews) {
        count += TFSCountTabLabelsInSubtree(sub, maxCount - count);
        if (count >= maxCount) break;
    }
    return count;
}

// 中间的 + 号按钮（白色圆角、黑色加号）：类名含 Plus，或
// accessibilityLabel 含 + / 拍摄 / Create，且横向居中、
// 按钮大小。只是辅助信号——万一标签是图片而不是文字时用。
static BOOL TFSViewIsCenterPlusButton(UIView *view, UIView *bar) {
    CGRect inBar = [view convertRect:view.bounds toView:bar];
    CGFloat centerX = bar.bounds.size.width / 2;
    CGFloat viewCenterX = CGRectGetMidX(inBar);
    if (fabs(viewCenterX - centerX) > 40) return NO;
    if (inBar.size.width < 25 || inBar.size.width > 100) return NO;
    if (inBar.size.height < 20 || inBar.size.height > 70) return NO;
    NSString *className = NSStringFromClass([view class]);
    if ([className containsString:@"Plus"]) return YES;
    NSString *label = view.accessibilityLabel ?: @"";
    if ([label containsString:@"+"] || [label containsString:@"拍摄"] ||
        [label containsString:@"Create"] || [label containsString:@"Shoot"]) return YES;
    return NO;
}

static BOOL TFSBarHasCenterPlusButton(UIView *bar) {
    for (UIView *sub in bar.subviews) {
        if (TFSViewIsCenterPlusButton(sub, bar)) return YES;
        for (UIView *grand in sub.subviews) {
            if (TFSViewIsCenterPlusButton(grand, bar)) return YES;
        }
    }
    return NO;
}

// 这个 view 像不像底栏？几何：满宽、贴底、高 40-130pt；
// 内容：至少 2 个底栏标签，或 1 个标签 + 中间 + 号。
static BOOL TFSViewLooksLikeTabBar(UIView *view, UIWindow *window) {
    if (!view || !window) return NO;
    CGRect inWindow = [view convertRect:view.bounds toView:window];
    CGFloat screenW = [UIScreen mainScreen].bounds.size.width;
    CGFloat screenH = [UIScreen mainScreen].bounds.size.height;
    if (inWindow.size.width < screenW - 4) return NO;          // 必须满宽
    if (fabs(CGRectGetMaxY(inWindow) - screenH) > 4) return NO; // 必须贴底
    if (inWindow.size.height < 40 || inWindow.size.height > 130) return NO;
    NSInteger labels = TFSCountTabLabelsInSubtree(view, 2);
    if (labels >= 2) return YES;
    if (labels >= 1 && TFSBarHasCenterPlusButton(view)) return YES;
    return NO;
}

static BOOL TFSColorIsDarkOpaque(UIColor *color) {
    if (!color) return NO;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return NO;
    if (a < 0.9) return NO;
    CGFloat lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    return lum < 0.3;
}

// 深度优先遍历，收集所有像底栏的 view；优先选背景深色不透明
// 的（真正的黑底栏），再选面积最小的（内层底栏优先于外层容器）。
static void TFSCollectTabBarCandidates(UIView *view, UIWindow *window, NSMutableArray<UIView *> *out) {
    if (!view) return;
    if (TFSViewLooksLikeTabBar(view, window)) [out addObject:view];
    for (UIView *sub in view.subviews) TFSCollectTabBarCandidates(sub, window, out);
}

static UIView *TFSFindTabBarInWindow(UIWindow *window) {
    if (!window) return nil;
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    TFSCollectTabBarCandidates(window, window, candidates);
    UIView *best = nil;
    BOOL bestHasDarkBg = NO;
    CGFloat bestArea = CGFLOAT_MAX;
    for (UIView *c in candidates) {
        BOOL darkBg = TFSColorIsDarkOpaque(c.backgroundColor);
        CGFloat area = c.bounds.size.width * c.bounds.size.height;
        if (!best) {
            best = c; bestHasDarkBg = darkBg; bestArea = area;
            continue;
        }
        if (darkBg && !bestHasDarkBg) {
            best = c; bestHasDarkBg = YES; bestArea = area;
            continue;
        }
        if (darkBg == bestHasDarkBg && area < bestArea) {
            best = c; bestArea = area;
        }
    }
    return best;
}

// 底栏的直接子 view 是不是背景层：UIControl / UILabel / 含底栏
// 标签的一律不是（那是按钮）；其余的，_UIBarBackground、毛玻璃、
// 全尺寸纯色层（不透明）、全尺寸图片背景、细分割线，都是背景。
static BOOL TFSBarSubviewIsBackground(UIView *sub, UIView *bar) {
    if ([sub isKindOfClass:[UIControl class]]) return NO;
    if ([sub isKindOfClass:[UILabel class]]) return NO;
    if (TFSCountTabLabelsInSubtree(sub, 1) >= 1) return NO;
    NSString *className = NSStringFromClass([sub class]);
    if ([className isEqualToString:@"_UIBarBackground"]) return YES;
    if ([sub isKindOfClass:[UIVisualEffectView class]]) return YES;
    CGRect f = sub.frame;
    CGFloat barW = bar.bounds.size.width;
    CGFloat barH = bar.bounds.size.height;
    if (f.size.width >= barW * 0.7 && f.size.height >= barH * 0.7) {
        UIColor *bg = sub.backgroundColor;
        if (bg && CGColorGetAlpha(bg.CGColor) >= 0.5) return YES;
        if ([sub isKindOfClass:[UIImageView class]]) return YES;
        return NO;
    }
    if (f.size.height > 0 && f.size.height < 1 && f.size.width > barW * 0.7) return YES;
    return NO;
}

static void TFSApplyTransparencyToBar(UIView *bar) {
    if (!bar) return;
    if (!TFSHiddenBackgroundViews) {
        TFSHiddenBackgroundViews = [NSHashTable weakObjectsHashTable];
    }
    if (!TFSTabBarOriginalBackgroundColor) {
        TFSTabBarOriginalBackgroundColor = bar.backgroundColor;
        TFSTabBarOriginalOpaque = bar.opaque;
    }
    bar.backgroundColor = [UIColor clearColor];
    bar.opaque = NO;
    for (UIView *sub in bar.subviews) {
        if (TFSBarSubviewIsBackground(sub, bar)) {
            sub.hidden = YES;
            [TFSHiddenBackgroundViews addObject:sub];
        }
    }
}

// 离开视频流时把底栏恢复原样（其它页的图标颜色是按有底色设计
// 的，透明底栏在浅色页面上会看不清）。
static void TFSRestoreTabBar(void) {
    UIView *bar = TFSFoundTabBar;
    if (bar && TFSTabBarOriginalBackgroundColor) {
        bar.backgroundColor = TFSTabBarOriginalBackgroundColor;
        bar.opaque = TFSTabBarOriginalOpaque;
    }
    for (UIView *v in TFSHiddenBackgroundViews) {
        v.hidden = NO;
    }
    [TFSHiddenBackgroundViews removeAllObjects];
    TFSTabBarOriginalBackgroundColor = nil;
}

// 找到最大的 UITableView（视频流的表）。
static UITableView *TFSFindLargestTableView(UIView *root) {
    UITableView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:root];
    while (stack.count > 0) {
        UIView *v = stack.lastObject;
        [stack removeLastObject];
        if ([v isKindOfClass:[UITableView class]]) {
            CGFloat area = v.bounds.size.width * v.bounds.size.height;
            if (area > bestArea) { bestArea = area; best = (UITableView *)v; }
        }
        [stack addObjectsFromArray:v.subviews];
    }
    return best;
}

// 底栏透明（与类名无关）。缓存命中时直接复用，不再遍历；
// 缓存失效时最多每 0.5 秒全树找一次。
static void TFSEnsureTabBarTransparent(void) {
    UIWindow *window = TFSKeyWindow();
    if (!window) return;
    UIView *bar = TFSFoundTabBar;
    if (!bar || !bar.window) {
        NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
        if (now - TFSLastBarSearchTime < 0.5) return;
        TFSLastBarSearchTime = now;
        bar = TFSFindTabBarInWindow(window);
        if (bar) {
            // 新找到的底栏实例：丢掉旧实例保存的状态，下次 apply 时
            // 重新保存这个实例的原始底色。
            if (bar != TFSFoundTabBar) {
                TFSTabBarOriginalBackgroundColor = nil;
                [TFSHiddenBackgroundViews removeAllObjects];
            }
            TFSFoundTabBar = bar;
            // 用实测的底栏高度校准拉伸计算。
            if (bar.bounds.size.height >= 30) {
                TFSOriginalTabBarHeight = bar.bounds.size.height;
                TFSCurrentTabBarHeight = bar.bounds.size.height;
            }
        }
    }
    if (bar) TFSApplyTransparencyToBar(bar);
}

// 视频画面拉伸（尽力而为）：把 feed 控制器的 view 和其中最大
// 的表拉到父视图全高。TikTok 的 cell 高度若是按旧高度缓存的，
// 这一招可能不生效——那时底栏透了，下面仍是黑的，需要在真机
// 上用 FLEX 之类工具找到 TikTok 真正的播放器容器类再修。
static void TFSStretchFeedView(UIViewController *vc) {
    if (!vc || !vc.view || !vc.view.superview) return;
    CGRect f = vc.view.frame;
    CGFloat ph = vc.view.superview.bounds.size.height;
    if (f.size.height < ph - 0.5) {
        f.size.height = ph;
        vc.view.frame = f;
    }
    UITableView *table = TFSFindLargestTableView(vc.view);
    if (table && table.superview) {
        CGRect tf = table.frame;
        CGFloat th = table.superview.bounds.size.height;
        if (tf.size.height < th - 0.5) {
            tf.size.height = th;
            table.frame = tf;
        }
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
    TFSEnsureTabBarTransparent();
}

%end

%hook AWEDPlayerViewController_Merge

- (void)viewDidLayoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(contentView)]) {
        TFSStretchContentViewToFullHeight(self.contentView);
    }
    TFSEnsureTabBarTransparent();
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

#pragma mark - 0.1.1: confirmed TikTok feed controllers (class-name-independent)

// AWENewFeedTableViewController / AWEFeedContainerViewController 在
// 三份公开 TikTok 头文件里都有（BHTikTok、BHTikTokPlusPlus、tuxi），
// 且都被 BHTikTok++ / tuxi 实际 hook 过，是 TikTok 里确认存在的
// feed 控制器。从这里触发与类名无关的底栏查找 + 拉伸。
%hook AWENewFeedTableViewController

- (void)viewDidLayoutSubviews {
    %orig;
    TFSEnsureTabBarTransparent();
    TFSStretchFeedView(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    TFSEnsureTabBarTransparent();
    TFSStretchFeedView(self);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    TFSRestoreTabBar();
}

%end

%hook AWEFeedContainerViewController

- (void)viewDidLayoutSubviews {
    %orig;
    TFSEnsureTabBarTransparent();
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
