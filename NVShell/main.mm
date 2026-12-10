#include <UIKit/UIKit.h>
#include <dlfcn.h>
#import "NVNotice.h"
#import "NVOverlay.h"
#import "NVPet.h"
#import "NVTouchFX.h"

#ifdef __cplusplus
extern "C" int NVFallbackLaunch(int argc, char *argv[]);
#else
extern int NVFallbackLaunch(int argc, char *argv[]);
#endif

static void *NVLoadUnityFramework(void) {
    NSString *fwPath = [[[NSBundle mainBundle] privateFrameworksPath]
                        stringByAppendingPathComponent:@"UnityFramework.framework"];
    NSError *err = nil;
    NSBundle *fw = [NSBundle bundleWithPath:fwPath];
    BOOL ok = fw ? [fw loadAndReturnError:&err] : NO;
    NSLog(@"NV: bundle load=%d err=%@ path=%@", (int)ok, err, fwPath);

    NSString *bin = [fwPath stringByAppendingPathComponent:@"UnityFramework"];
    void *h = dlopen(bin.UTF8String, RTLD_NOW | RTLD_GLOBAL);
    if (!h) {
        NSLog(@"NV: dlopen failed %s", dlerror());
    } else {
        NSLog(@"NV: dlopen ok");
    }
    return h;
}

static int NVRunMain(int argc, char *argv[]) {
    typedef int (*RunFn)(int, char**);
    RunFn run = NULL;

    void *h = NVLoadUnityFramework();
    if (h) {
        run = (RunFn)dlsym(h, "runUIApplicationMainWithArgc");
    }
    if (!run) {
        run = (RunFn)dlsym(RTLD_DEFAULT, "runUIApplicationMainWithArgc");
    }
    if (!run) {
        run = (RunFn)dlsym(RTLD_NEXT, "runUIApplicationMainWithArgc");
    }
    if (!run) {
        NSLog(@"NV: runUIApplicationMainWithArgc missing -> native shell");
        return NVFallbackLaunch(argc, argv);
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
    for (double t = 0.8; t <= 3.4; t += 0.4) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVNeuterNotice();
        });
    }
    return run(argc, argv);
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return NVRunMain(argc, argv);
    }
}
