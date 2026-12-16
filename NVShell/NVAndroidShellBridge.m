#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Android APK 的外壳是 Dex/JNI，iOS 不能直接加载。
// 这里是在 NVShell 的 Unity 主界面路径上复刻其外部契约的 iOS 原生桥：
// 自动把 Android 外壳首页覆盖在真实 Unity 窗口上；点蓝色“开始创作”卡回到 Unity。

static UIViewController *NVAndroidMakeShellVC(void);
static char NVChildShellKey;

@interface NVAndroidShellContainer : UIViewController
@end

@implementation NVAndroidShellContainer {
    UIViewController *_child;
    UIButton *_unityButton;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    self.modalPresentationStyle = UIModalPresentationFullScreen;

    UIViewController *child = objc_getAssociatedObject(self, &NVChildShellKey) ?: NVAndroidMakeShellVC();
    if (child) {
        [self addChildViewController:child];
        child.view.frame = self.view.bounds;
        child.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.view addSubview:child.view];
        [child didMoveToParentViewController:self];
        _child = child;
    }

    // 白首页的蓝色“开始创作”卡（横向 padding 20，卡高 196）。
    CGFloat top = 44.0;
    if (@available(iOS 13.0, *)) {
        UIWindowScene *scene = (UIWindowScene *)self.view.window.windowScene;
        if (scene) top = scene.statusBarManager.statusBarFrame.size.height;
    }
    if (top < 20.0) top = 44.0;
    _unityButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _unityButton.backgroundColor = [UIColor clearColor];
    _unityButton.frame = CGRectMake(20.0, top + 44.0, self.view.bounds.size.width - 40.0, 208.0);
    _unityButton.accessibilityLabel = @"进入 Unity";
    [_unityButton addTarget:self action:@selector(nvEnterUnity) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_unityButton];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat top = 44.0;
    if (@available(iOS 13.0, *)) {
        UIWindowScene *scene = (UIWindowScene *)self.view.window.windowScene;
        if (scene) top = scene.statusBarManager.statusBarFrame.size.height;
    }
    if (top < 20.0) top = 44.0;
    _unityButton.frame = CGRectMake(20.0, top + 44.0, self.view.bounds.size.width - 40.0, 208.0);
}

- (void)nvEnterUnity {
    [self dismissViewControllerAnimated:YES completion:^{
        NSLog(@"[NVAndroidShell] back to Unity");
    }];
}
@end

static UIWindow *NVAndroidKeyWindow(void) {
    UIWindow *fallback = nil;
    for (UIWindow *w in UIApplication.sharedApplication.windows) {
        if (!w.isHidden && w.rootViewController) {
            if (w.isKeyWindow) return w;
            if (!fallback) fallback = w;
        }
    }
    return fallback;
}

static UIViewController *NVAndroidTopController(void) {
    UIWindow *w = NVAndroidKeyWindow();
    UIViewController *vc = w.rootViewController;
    while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static UIViewController *NVAndroidMakeShellVC(void) {
    Class factory = NSClassFromString(@"NVWhiteHomeFactory")
                 ?: NSClassFromString(@"NVShell.NVWhiteHomeFactory");
    SEL sel = NSSelectorFromString(@"makeViewController");
    if (!factory || ![factory respondsToSelector:sel]) return nil;
    IMP imp = [factory methodForSelector:sel];
    id (*fn)(id, SEL) = (id (*)(id, SEL))imp;
    UIViewController *base = fn(factory, sel);
    if (!base) return nil;
    return base;
}

void NVAndroidShellOpen(void) {
    UIViewController *base = NVAndroidTopController();
    if (!base) return;
    if ([base isKindOfClass:NSClassFromString(@"NVAndroidShellContainer")]) return;
    UIViewController *shell = NVAndroidMakeShellVC();
    if (!shell) return;
    NVAndroidShellContainer *wrap = [[NVAndroidShellContainer alloc] init];
    wrap.modalPresentationStyle = UIModalPresentationFullScreen;
    // 把外壳 VC 交给容器自己挂载：用临时属性传递。
    objc_setAssociatedObject(wrap, &NVChildShellKey, shell, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [base presentViewController:wrap animated:YES completion:^{
        NSLog(@"[NVAndroidShell] attached over Unity root=%@", NSStringFromClass(base.class));
    }];
}

// 兼容 com.winter.loader.PluginManage 在 Android 侧的对外入口名。
@interface NVPluginManageCompat : NSObject
+ (int)getVipState;
+ (int)getNewHomeState;
+ (void)invokeUiEntry;
+ (void)notifyCopywritingMenuClicked;
+ (void)dispatchHostActivityLifecycle:(NSString *)name;
@end

@implementation NVPluginManageCompat
+ (int)getVipState { return 1; }
+ (int)getNewHomeState { return 1; }
+ (void)invokeUiEntry { dispatch_async(dispatch_get_main_queue(), ^{ NVAndroidShellOpen(); }); }
+ (void)notifyCopywritingMenuClicked { NSLog(@"[NVAndroidShell] copywriting menu clicked"); }
+ (void)dispatchHostActivityLifecycle:(NSString *)name {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"NVAndroidShellLifecycle"
                                                        object:nil
                                                      userInfo:@{@"event": name ?: @""}];
}
@end

void NVAndroidShellAttachToUnity(void) {
    for (int i = 0; i < 8; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.9 + i * 0.4) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVAndroidShellOpen();
        });
    }
}
