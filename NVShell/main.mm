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
        // 主界面走完整原生复刻（仿原版 NV MAX），点击全部可控
        return NVFallbackLaunch(argc, argv);
    }
}
