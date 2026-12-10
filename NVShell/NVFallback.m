#import <UIKit/UIKit.h>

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
