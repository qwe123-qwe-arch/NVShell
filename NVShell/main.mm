#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "NVOverlay.h"
#import "NVNotice.h"

@interface UnityFramework : NSObject
+ (UnityFramework *)getInstance;
- (void)runUIApplicationMainWithArgc:(int)argc argv:(char **)argv;
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        NSString *fwPath = [[[NSBundle mainBundle] bundlePath]
                            stringByAppendingPathComponent:@"Frameworks/UnityFramework.framework"];
        NSBundle *bundle = [NSBundle bundleWithPath:fwPath];
        if (!bundle || ![bundle load]) {
            NSLog(@"[NV] UnityFramework load failed: %@", fwPath);
            return 1;
        }
        UnityFramework *ufw = [UnityFramework getInstance];
        if (!ufw) {
            NSLog(@"[NV] UnityFramework getInstance nil");
            return 1;
        }
        NVPoisonNoticePrefs();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVOverlayInstall();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.8 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        [ufw runUIApplicationMainWithArgc:argc argv:argv];
    }
    return 0;
}
