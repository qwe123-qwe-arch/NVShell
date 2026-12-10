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

static int (*NVRunFn(void))(int, char **) {
    void *h = NVLoadUnityFramework();
    int (*run)(int, char **) = NULL;
    if (h) { run = (int (*)(int, char **))dlsym(h, "runUIApplicationMainWithArgc"); }
    if (!run) { run = (int (*)(int, char **))dlsym(RTLD_DEFAULT, "runUIApplicationMainWithArgc"); }
    if (!run) { run = (int (*)(int, char **))dlsym(RTLD_NEXT, "runUIApplicationMainWithArgc"); }
    return run;
}

// UnityFramework 的 ObjC 入口：+getInstance 然后 -runUIApplicationMainWithArgc:argv:
static BOOL NVRunUnityViaObjC(int argc, char *argv[]) {
    Class uf = NSClassFromString(@"UnityFramework");
    if (!uf) {
        NSLog(@"NV: UnityFramework class missing");
        return NO;
    }
    id inst = nil;
    SEL g = NSSelectorFromString(@"getInstance");
    if ([uf respondsToSelector:g]) {
        id (*gf)(id, SEL) = (id (*)(id, SEL))[uf methodForSelector:g];
        inst = gf(uf, g);
    }
    if (!inst) {
        NSLog(@"NV: UnityFramework instance missing");
        return NO;
    }
    SEL r = NSSelectorFromString(@"runUIApplicationMainWithArgc:argv:");
    if (![inst respondsToSelector:r]) {
        NSLog(@"NV: runUIApplicationMainWithArgc:argv: missing");
        return NO;
    }
    NSLog(@"NV: unity start via ObjC");
    void (*rf)(id, SEL, int, char **) = (void (*)(id, SEL, int, char **))[inst methodForSelector:r];
    rf(inst, r, argc, argv);
    return YES;
}

static int NVRunMain(int argc, char *argv[]) {
    int (*run)(int, char **) = NVRunFn();
    if (!run) {
        NSLog(@"NV: runUIApplicationMainWithArgc missing -> try ObjC entry");
        if (NVRunUnityViaObjC(argc, argv)) {
            return 0;
        }
        NSLog(@"NV: unity core unavailable -> native shell");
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
