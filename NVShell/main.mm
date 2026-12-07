#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "NVOverlay.h"
@interface UnityFramework : NSObject
+ (UnityFramework *)getInstance;
- (void)runUIApplicationMainWithArgc:(int)argc argv:(char **)argv;
@end
static void NVScheduleDismiss(void) {
for (double t = 1.8; t <= 6.0; t += 1.0) {
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVDismissDialog();
});
}
}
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
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVOverlayInstall();
NVScheduleDismiss();
});
[ufw runUIApplicationMainWithArgc:argc argv:argv];
}
return 0;
}