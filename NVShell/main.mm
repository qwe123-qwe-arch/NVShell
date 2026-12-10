#include <UIKit/UIKit.h>
#include <dlfcn.h>
#include <objc/message.h>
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
    NSLog(@"NV: bundle load=%d err=%@", (int)ok, err);

    NSString *bin = [fwPath stringByAppendingPathComponent:@"UnityFramework"];
    void *h = dlopen(bin.UTF8String, RTLD_NOW | RTLD_GLOBAL | RTLD_NODELETE);
    if (!h) {
        NSLog(@"NV: dlopen failed %s", dlerror());
    } else {
        NSLog(@"NV: dlopen ok");
    }
    return h;
}

// UnityFramework 的真实入口是 ObjC：+[UnityFramework getInstance] 然后
// -runUIApplicationMainWithArgc:argv:
static int NVLaunchUnityViaObjC(int argc, char *argv[]) {
    Class uf = NSClassFromString(@"UnityFramework");
    if (!uf) {
        uf = NSClassFromString(@"UnityFramework.UnityFramework");
    }
    if (!uf) {
        NSLog(@"NV: UnityFramework class not registered");
        return -1;
    }

    SEL getSel = NSSelectorFromString(@"getInstance");
    if (![uf respondsToSelector:getSel]) {
        NSLog(@"NV: +getInstance missing");
        return -1;
    }
    id inst = ((id (*)(id, SEL))objc_msgSend)(uf, getSel);
    if (!inst) {
        NSLog(@"NV: getInstance returned nil");
        return -1;
    }

    SEL runSel = NSSelectorFromString(@"runUIApplicationMainWithArgc:argv:");
    if (![inst respondsToSelector:runSel]) {
        NSLog(@"NV: -runUIApplicationMainWithArgc:argv: missing");
        return -1;
    }

    NSLog(@"NV: unity objc launch argc=%d", argc);
    int (*fn)(id, SEL, int, char **) = (int (*)(id, SEL, int, char **))objc_msgSend;
    return fn(inst, runSel, argc, argv);
}

static void NVScheduleShell(void) {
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
}

static int NVRunMain(int argc, char *argv[]) {
    void *h = NVLoadUnityFramework();
    NVScheduleShell();

    // 先走 ObjC 入口（官方接口），再退回 C 符号
    int rc = NVLaunchUnityViaObjC(argc, argv);
    if (rc >= 0) {
        return rc;
    }

    typedef int (*RunFn)(int, char **);
    RunFn run = NULL;
    if (h) run = (RunFn)dlsym(h, "runUIApplicationMainWithArgc");
    if (!run) run = (RunFn)dlsym(RTLD_DEFAULT, "runUIApplicationMainWithArgc");
    if (!run) run = (RunFn)dlsym(RTLD_NEXT, "runUIApplicationMainWithArgc");

    if (!run) {
        NSLog(@"NV: no unity entry -> native shell");
        return NVFallbackLaunch(argc, argv);
    }

    return run(argc, argv);
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return NVRunMain(argc, argv);
    }
}
