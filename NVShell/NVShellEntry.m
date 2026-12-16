#import <UIKit/UIKit.h>

// Unity 全屏模式下浮一个 48pt 小圆钮，点它进 Android 外壳覆盖层（新世界/回收站/主题/状态栏/关于我们）。
extern void NVAndroidShellOpen(void);
@interface UIViewController (NVEntryShell)
- (void)nvOpenShell;
@end

static UIWindow *gNVEntryWindow = nil;

@interface NVEntryController : UIViewController
@end

@implementation NVEntryController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(1, 1, 46, 46);
    b.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.30];
    b.layer.cornerRadius = 23.0;
    b.layer.borderWidth = 0.5;
    b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.40].CGColor;
    b.layer.masksToBounds = YES;
    [b setTitle:@"≡" forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [b addTarget:self action:@selector(nvTapEntry) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}

- (void)nvTapEntry {
    NVAndroidShellOpen();
    return;
    UIWindow *key = nil;
    for (UIWindow *w in UIApplication.sharedApplication.windows) {
        if (w == gNVEntryWindow) { continue; }
        if (w.isKeyWindow) { key = w; break; }
    }
    if (!key) {
        for (UIWindow *w in UIApplication.sharedApplication.windows) {
            if (w != gNVEntryWindow) { key = w; break; }
        }
    }
    UIViewController *vc = key.rootViewController;
    while (vc.presentedViewController) { vc = vc.presentedViewController; }
    if ([vc respondsToSelector:@selector(nvOpenShell)]) {
        [vc nvOpenShell];
    }
}

@end

void NVEntryInstall(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (gNVEntryWindow) { return; }

        UIWindowScene *scene = nil;
        for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
            if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)s; break; }
        }
        if (!scene) { return; }

        CGFloat W = scene.screen.bounds.size.width;
        CGFloat top = 8.0;
        if (@available(iOS 13.0, *)) {
            top = scene.statusBarManager.statusBarFrame.size.height;
        }
        if (top < 20.0) { top = 44.0; }

        gNVEntryWindow = [[UIWindow alloc] initWithWindowScene:scene];
        gNVEntryWindow.windowLevel = UIWindowLevelNormal + 30.0;
        gNVEntryWindow.backgroundColor = [UIColor clearColor];
        gNVEntryWindow.rootViewController = [[NVEntryController alloc] init];
        gNVEntryWindow.frame = CGRectMake(W - 58.0, top + 6.0, 48.0, 48.0);
        gNVEntryWindow.hidden = NO;
    });
}
