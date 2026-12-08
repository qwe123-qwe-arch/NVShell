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
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVOverlayInstall();
        });
        // 运行时把 UINotice / NoticeView 的弹窗方法指针置空，从根上不创建浮笙公告。
        // Unity 程序集加载时间不定，后台队列里重试几次。
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            for (int i = 0; i < 6; i++) {
                usleep(700 * 1000);
                NVNeuterNotice();
            }
        });
        [ufw runUIApplicationMainWithArgc:argc argv:argv];
    }
    return 0;
}
