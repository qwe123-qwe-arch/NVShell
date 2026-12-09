#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

// 在 Unity 程序集加载完成后调用：把 UINotice / NoticeView 的弹窗方法指针改成空实现，
// 从运行时层面“摘掉”浮笙公告（不碰 global-metadata，不影响其它逻辑）。
void NVNeuterNotice(void);
void NVPoisonNoticePrefs(void);

#ifdef __cplusplus
}
#endif
