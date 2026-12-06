#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

@interface UnityFramework : NSObject
+ (UnityFramework *)getInstance;
- (void)runUIApplicationMainWithArgc:(int)argc argv:(char **)argv;
- (void)runEmbeddedWithArgc:(int)argc argv:(char **)argv appLaunchOpts:(NSDictionary *)opts;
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
        [ufw runUIApplicationMainWithArgc:argc argv:argv];
    }
    return 0;
}
