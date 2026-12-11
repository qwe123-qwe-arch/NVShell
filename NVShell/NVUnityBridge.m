#import "NVUnityBridge.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface UnityFramework : NSObject
+ (UnityFramework *)getInstance;
- (void)runEmbeddedWithArgc:(int)argc argv:(char **)argv appLaunchOpts:(NSDictionary *)opts;
- (void)runUIApplicationMainWithArgc:(int)argc argv:(char **)argv;
- (void)showUnityWindow;
@end

static UnityFramework *_nvFW = nil;

BOOL NVUnityLoad(void) {
    if (_nvFW) return YES;
    NSString *fwPath = [[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:@"Frameworks/UnityFramework.framework"];
    NSBundle *b = [NSBundle bundleWithPath:fwPath];
    if (!b) { NSLog(@"[NV] no framework bundle at %@", fwPath); return NO; }
    if (![b load]) { NSLog(@"[NV] framework dlopen failed"); return NO; }
    Class cls = NSClassFromString(@"UnityFramework");
    if (!cls) { NSLog(@"[NV] class UnityFramework missing"); return NO; }
    _nvFW = [cls getInstance];
    NSLog(@"[NV] framework loaded, instance=%@", _nvFW);
    return _nvFW != nil;
}

void NVUnityBoot(NSDictionary *launchOptions) {
    if (!_nvFW) { if (!NVUnityLoad()) return; }
    char *argv[] = { "NVShell", NULL };
    [_nvFW runEmbeddedWithArgc:1 argv:argv appLaunchOpts:launchOptions ?: @{}];
}

void NVUnityShow(void) {
    if (_nvFW) [_nvFW showUnityWindow];
}

int NVUnityMain(int argc, char *argv[]) {
    if (!NVUnityLoad()) return 1;
    [_nvFW runUIApplicationMainWithArgc:argc argv:argv];
    return 0;
}
