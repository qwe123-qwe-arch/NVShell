#import <UIKit/UIKit.h>

// 内核加载失败时（如模拟器/缺库）直接起原生外壳，避免直接退出
@interface NVFallbackAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation NVFallbackAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];

    UIViewController *root = nil;
    Class f = NSClassFromString(@"NVOverlayFactory");
    SEL sel = NSSelectorFromString(@"makeViewController");
    if (f && [f respondsToSelector:sel]) {
        IMP imp = [f methodForSelector:sel];
        id (*fn)(id, SEL) = (id (*)(id, SEL))imp;
        root = fn(f, sel);
    }
    if (!root) {
        root = [UIViewController new];
        root.view.backgroundColor = [UIColor whiteColor];
    }

    self.window.rootViewController = root;
    [self.window makeKeyAndVisible];
    NSLog(@"NV: fallback shell launched (unity core unavailable)");
    return YES;
}

@end

int NVFallbackLaunch(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, @"NVFallbackAppDelegate");
    }
}
