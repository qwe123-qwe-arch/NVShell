// NVRouteFix.m
// 修正 NVRouteView 全屏 pointInside 返回 YES 导致 Unity 收不到触摸的问题。
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static CGRect NVGetRect(id view, const char *selName) {
    SEL sel = sel_getUid(selName);
    if (![view respondsToSelector:sel]) { return CGRectZero; }
    CGRect (*fn)(id, SEL) = (CGRect (*)(id, SEL))objc_msgSend;
    return fn(view, sel);
}

// 首页容器：与 window 等大、白色不透明、且可见
static BOOL NVHomeVisibleOver(id router) {
    UIView *rv = (UIView *)router;
    UIWindow *win = [rv window];
    if (!win) { return NO; }
    for (UIView *v in win.subviews) {
        if (v == rv || v.hidden) { continue; }
        if (v.alpha < 0.05) { continue; }
        if (!CGRectEqualToRect(v.frame, win.bounds)) { continue; }
        UIColor *bg = v.backgroundColor;
        if (!bg) { continue; }
        CGFloat r = 0, g = 0, b = 0, a = 0;
        if (![bg getRed:&r green:&g blue:&b alpha:&a]) { continue; }
        if (a > 0.9 && r > 0.9 && g > 0.9 && b > 0.9) { return YES; }
    }
    return NO;
}

static BOOL NVRoutePointInside(id self, SEL _cmd, CGPoint point, UIEvent *event) {
    if ([(UIView *)self isHidden]) { return NO; }
    CGRect card = NVGetRect(self, "cardRect");
    CGRect imp = NVGetRect(self, "importRect");
    BOOL hasCard = card.size.width > 0 && card.size.height > 0;
    BOOL hasImp = imp.size.width > 0 && imp.size.height > 0;
    if (!hasCard && !hasImp) { return NO; }
    if (hasCard && CGRectContainsPoint(card, point)) { return YES; }
    if (hasImp && CGRectContainsPoint(imp, point)) { return YES; }
    return NVHomeVisibleOver(self);
}

static void NVRouteFixApply(void) {
    Class cls = NSClassFromString(@"NVRouteView");
    if (!cls) { return; }
    Method m = class_getInstanceMethod(cls, @selector(pointInside:withEvent:));
    if (m) { method_setImplementation(m, (IMP)NVRoutePointInside); }
}

__attribute__((constructor)) static void NVRouteFixInstall(void) {
    NVRouteFixApply();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVRouteFixApply();
    });
}
