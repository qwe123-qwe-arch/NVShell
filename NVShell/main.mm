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

// 包内放 nvunity.flag → 开机后自动把 Unity 拉起来并切到 Unity 窗口（Unity 预览包）。
// 不放假则维持原生外壳，和原来一样。
static BOOL NVUnityPreviewMode(void) {
    return [[NSBundle mainBundle] pathForResource:@"nvunity" ofType:@"flag"] != nil;
}

static void NVScheduleShell(void) {
    NVPoisonNoticePrefs();
    NVTouchFXInstall();

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVPetInstall();
    });
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        NVScheduleShell();
        if (NVUnityPreviewMode()) {
            NSLog(@"NV: Unity 预览模式");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                NVUnityBoot(nil);
            });
            for (double t = 1.4; t <= 4.6; t += 0.8) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    NVUnityShow();
                });
            }
        }
        // 主界面走完整原生复刻（仿原版 NV MAX），点击全部可控
        return NVFallbackLaunch(argc, argv);
    }
}
