#import <UIKit/UIKit.h>

// 内核加载失败时直接起原生外壳，避免退出或白屏。
@interface NVFallbackAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

static UIViewController *NVFactoryViewController(void) {
    NSArray *names = @[@"NVShell.NVWhiteHomeFactory", @"NVWhiteHomeFactory", @"NVShell.NVOverlayFactory", @"NVShell.NVMaxHomeFactory"];
    for (NSString *n in names) {
        Class f = NSClassFromString(n);
        SEL sel = NSSelectorFromString(@"makeViewController");
        if (f && [f respondsToSelector:sel]) {
            IMP imp = [f methodForSelector:sel];
            id (*fn)(id, SEL) = (id (*)(id, SEL))imp;
            UIViewController *vc = fn(f, sel);
            if (vc && vc.view) {
                NSLog(@"NV: fallback factory hit %@", n);
                return vc;
            }
        }
    }
    NSLog(@"NV: fallback factory missing");
    return nil;
}

// 保底页：黑底 + 明确文案，绝不会是纯白
static UIViewController *NVDiagViewController(void) {
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = [UIColor colorWithRed:0.05 green:0.05 blue:0.07 alpha:1.0];

    UILabel *t = [UILabel new];
    t.text = @"NV MAX";
    t.textColor = UIColor.whiteColor;
    t.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
    t.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *s = [UILabel new];
    s.text = @"Unity 内核未启动，已进入原生外壳";
    s.textColor = [UIColor colorWithWhite:0.7 alpha:1.0];
    s.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    s.numberOfLines = 0;
    s.textAlignment = NSTextAlignmentCenter;
    s.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"进入界面" forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor colorWithRed:0.22 green:0.47 blue:0.98 alpha:1.0];
    b.layer.cornerRadius = 14;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b addTarget:vc action:@selector(nvOpenShell) forControlEvents:UIControlEventTouchUpInside];

    [vc.view addSubview:t];
    [vc.view addSubview:s];
    [vc.view addSubview:b];
    [NSLayoutConstraint activateConstraints:@[
        [t.centerXAnchor constraintEqualToAnchor:vc.view.centerXAnchor],
        [t.centerYAnchor constraintEqualToAnchor:vc.view.centerYAnchor constant:-60],
        [s.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor constant:32],
        [s.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-32],
        [s.topAnchor constraintEqualToAnchor:t.bottomAnchor constant:12],
        [b.centerXAnchor constraintEqualToAnchor:vc.view.centerXAnchor],
        [b.topAnchor constraintEqualToAnchor:s.bottomAnchor constant:28],
        [b.widthAnchor constraintEqualToConstant:180],
        [b.heightAnchor constraintEqualToConstant:48]
    ]];
    return vc;
}

@interface UIViewController (NVFallback)
- (void)nvOpenShell;
@end

@implementation UIViewController (NVFallback)
- (void)nvOpenShell {
    UIViewController *vc = NVFactoryViewController();
    if (!vc) { return; }
    vc.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:vc animated:YES completion:nil];
}
@end

@implementation NVFallbackAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];

    UIViewController *root = NVFactoryViewController();
    if (!root) {
        root = NVDiagViewController();
    }

    self.window.rootViewController = root;
    [self.window makeKeyAndVisible];

    // 0.9s 后自检：如果宿主视图没有任何子视图，说明工厂返回了空壳，换保底页
    __weak UIWindow *weakWin = self.window;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIWindow *w = weakWin;
        UIView *v = w.rootViewController.view;
        if (v && v.subviews.count == 0) {
            NSLog(@"NV: fallback empty root -> diag page");
            UIViewController *d = NVDiagViewController();
            w.rootViewController = d;
            [w makeKeyAndVisible];
        }
    });

    NSLog(@"NV: fallback shell launched root=%@", NSStringFromClass(self.window.rootViewController.class));
    return YES;
}

@end

int NVFallbackLaunch(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, @"NVFallbackAppDelegate");
    }
}
