#include <UIKit/UIKit.h>
#include <dlfcn.h>
#include <string>
#import "NVNotice.h"
#import "NVOverlay.h"
#import "NVPet.h"
#import "NVTouchFX.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        NSString *fwPath = [[[NSBundle mainBundle] privateFrameworksPath]
                            stringByAppendingPathComponent:@"UnityFramework.framework"];
        NSBundle *fw = [NSBundle bundleWithPath:fwPath];
        if (![fw load]) {
            NSLog(@"NV: UnityFramework load failed");
        }
        typedef int (*RunFn)(int, char**);
        RunFn runUIApplicationMainWithArgc =
            (RunFn)dlsym(RTLD_DEFAULT, "runUIApplicationMainWithArgc");
        if (!runUIApplicationMainWithArgc) {
            NSLog(@"NV: runUIApplicationMainWithArgc missing");
            return 1;
        }

        NVPoisonNoticePrefs();
        NVTouchFXInstall();

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVOverlayInstall();
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVPetInstall();
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.6 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });

        return runUIApplicationMainWithArgc(argc, argv);
    }
}
