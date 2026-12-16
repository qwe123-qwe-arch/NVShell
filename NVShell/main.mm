#include <UIKit/UIKit.h>
#include <dlfcn.h>
#include <objc/message.h>
#import "NVNotice.h"
#import "NVOverlay.h"
#import "NVPet.h"
#import "NVTouchFX.h"
#import "NVUnityBridge.h"

#ifdef __cplusplus
extern "C" int NVFallbackLaunch(int argc, char *argv[]);
#else
extern int NVFallbackLaunch(int argc, char *argv[]);
#endif

#ifdef __cplusplus
extern "C" void NVEntryInstall(void);
extern "C" void NVAndroidShellAttachToUnity(void);
#else
extern void NVEntryInstall(void);
#endif

// 包内放 nvunity.flag -> 主界面直接走 Unity 内核的 UGUI 首页（不套原生壳）。
static BOOL NVUnityMainMode(void) {
    return [[NSBundle mainBundle] pathForResource:@"nvunity" ofType:@"flag"] != nil;
}

static void NVScheduleShell(void) {
    NVPoisonNoticePrefs();
    NVTouchFXInstall();

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVPetInstall();
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVEntryInstall();
    });
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        NVScheduleShell();
        if (NVUnityMainMode()) {
            NSLog(@"NV: UGUI 首页模式");
            NVAndroidShellAttachToUnity();
            int r = NVUnityMain(argc, argv);
            NSLog(@"NV: unity main returned %d", r);
        }
        return NVFallbackLaunch(argc, argv);
    }
}
