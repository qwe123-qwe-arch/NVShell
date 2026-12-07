#import "NVOverlay.h"
#import <stdarg.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>

// v23：Unity 必须活。核心变化：
//  1. 启动即调用 UnityAppController 的 showUnityWindow / pause:NO，把 Unity 自己的窗口拉起来
//     （嵌入启动时它常处于隐藏/暂停状态 → 黑屏）。
//  2. 启动后 12 秒纯 Unity，不盖任何东西，屏幕底部显示运行时诊断
//     （窗口数、UnityView frame、layer、drawableSize、appState）。
//  3. 12 秒后浅色首页才盖上来，点击走 NVRouteView 真实触摸重放。

static UIView *gHomeView = nil;
static UIView *gRouterView = nil;
static UIButton *gBall = nil;
static UIWindow *gHostWindow = nil;
static UIView *gUnityView = nil;
static UILabel *gHUD = nil;
static UILabel *gDIAG = nil;
static NSTimer *gDiagTimer = nil;
static int gAttachTries = 0;
static BOOL gBusy = NO;

static UIView *NVScanForUnity(UIView *root);

#pragma mark - 日志

static void NVLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSLog(@"[NV] %@", msg);
    NSString *path = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject
                      stringByAppendingPathComponent:@"nv_tap.log"];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!fh) {
        [@"" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        fh = [NSFileHandle fileHandleForWritingAtPath:path];
    }
    NSDateFormatter *df = [NSDateFormatter new];
    df.dateFormat = @"HH:mm:ss";
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", [df stringFromDate:NSDate.date], msg];
    [fh seekToEndOfFile];
    [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
    [fh closeFile];
}

static void NVHUD(NSString *text) {
    if (!gHostWindow) { return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gHUD) {
            CGRect b = gHostWindow.bounds;
            gHUD = [[UILabel alloc] initWithFrame:CGRectMake(12, b.size.height - 96, b.size.width - 24, 34)];
            gHUD.font = [UIFont systemFontOfSize:11];
            gHUD.textColor = UIColor.whiteColor;
            gHUD.backgroundColor = [UIColor colorWithWhite:0 alpha:0.72];
            gHUD.textAlignment = NSTextAlignmentCenter;
            gHUD.numberOfLines = 2;
            gHUD.layer.cornerRadius = 8;
            gHUD.clipsToBounds = YES;
            gHUD.userInteractionEnabled = NO;
            gHUD.tag = 90210;
            [gHostWindow addSubview:gHUD];
        }
        gHUD.text = text;
        [gHostWindow bringSubviewToFront:gHUD];
        [NSObject cancelPreviousPerformRequestsWithTarget:gHUD selector:@selector(removeFromSuperview) object:nil];
        [gHUD performSelector:@selector(removeFromSuperview) withObject:nil afterDelay:2.6];
    });
}

#pragma mark - Unity 唤醒

static id NVUnityFramework(void) {
    Class c = NSClassFromString(@"UnityFramework");
    if (!c) { return nil; }
    if (![c respondsToSelector:@selector(getInstance)]) { return nil; }
    return ((id (*)(id, SEL))objc_msgSend)(c, @selector(getInstance));
}

static id NVUnityAppController(void) {
    id ufw = NVUnityFramework();
    if (!ufw || ![ufw respondsToSelector:@selector(appController)]) { return nil; }
    return ((id (*)(id, SEL))objc_msgSend)(ufw, @selector(appController));
}

static void NVWakeUnity(void) {
    id ufw = NVUnityFramework();
    if (!ufw) { NVLog(@"UnityFramework 类不存在"); return; }
    if ([ufw respondsToSelector:@selector(showUnityWindow)]) {
        ((void (*)(id, SEL))objc_msgSend)(ufw, @selector(showUnityWindow));
        NVLog(@"UnityFramework showUnityWindow");
    }
    id ac = NVUnityAppController();
    if (!ac) { NVLog(@"appController 为空"); return; }
    NVLog(@"appController=%@", NSStringFromClass([ac class]));
    if ([ac respondsToSelector:@selector(showUnityWindow)]) {
        ((void (*)(id, SEL))objc_msgSend)(ac, @selector(showUnityWindow));
        NVLog(@"appController showUnityWindow");
    }
    if ([ac respondsToSelector:@selector(pause:)]) {
        ((void (*)(id, SEL, int))objc_msgSend)(ac, @selector(pause:), 0);
        NVLog(@"appController pause:NO");
    }
    if ([ac respondsToSelector:@selector(applicationDidBecomeActive:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(ac, @selector(applicationDidBecomeActive:), UIApplication.sharedApplication);
        NVLog(@"appController applicationDidBecomeActive");
    }
}

#pragma mark - 诊断

static NSString *NVDescribeLayer(UIView *v) {
    CALayer *l = v.layer;
    NSString *s = NSStringFromClass([l class]);
    if ([l isKindOfClass:[CAMetalLayer class]]) {
        CAMetalLayer *m = (CAMetalLayer *)l;
        s = [s stringByAppendingFormat:@" draw=%.0fx%.0f", m.drawableSize.width, m.drawableSize.height];
    }
    return s;
}

static void NVUpdateDiag(void) {
    if (!gDIAG) { return; }
    NSMutableString *t = [NSMutableString string];
    UIApplication *app = UIApplication.sharedApplication;
    [t appendFormat:@"state=%ld windows=%lu\n", (long)app.applicationState, (unsigned long)app.windows.count];
    for (UIWindow *w in app.windows) {
        [t appendFormat:@"· %@ lv=%.0f hid=%d %@\n", NSStringFromClass([w class]), w.windowLevel, w.hidden, NSStringFromClass([w.rootViewController class])];
    }
    UIView *uv = gUnityView;
    if (uv) {
        [t appendFormat:@"UnityView %@ %@ hid=%d a=%.2f\n", NSStringFromClass([uv class]), NSStringFromCGRect(uv.frame), uv.hidden, uv.alpha];
        [t appendFormat:@"layer %@\n", NVDescribeLayer(uv)];
    } else {
        [t appendString:@"UnityView 未找到\n"];
    }
    gDIAG.text = t;
}

static void NVStartDiag(void) {
    if (!gHostWindow) { return; }
    if (!gDIAG) {
        CGRect b = gHostWindow.bounds;
        gDIAG = [[UILabel alloc] initWithFrame:CGRectMake(8, 44, b.size.width - 16, 96)];
        gDIAG.font = [UIFont fontWithName:@"Menlo" size:8] ?: [UIFont systemFontOfSize:8];
        gDIAG.textColor = UIColor.greenColor;
        gDIAG.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        gDIAG.numberOfLines = 0;
        gDIAG.userInteractionEnabled = NO;
        gDIAG.tag = 90213;
        [gHostWindow addSubview:gDIAG];
    }
    NVUpdateDiag();
    [gDiagTimer invalidate];
    gDiagTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *tm) {
        if (!gUnityView && gHostWindow) {
            gUnityView = NVScanForUnity(gHostWindow);
        }
        NVUpdateDiag();
    }];
}

static void NVStopDiag(void) {
    [gDiagTimer invalidate];
    gDiagTimer = nil;
    [gDIAG removeFromSuperview];
    gDIAG = nil;
}

#pragma mark - 找 Unity

static BOOL NVClassHas(UIView *v, NSString *needle) {
    return [NSStringFromClass(v.class) containsString:needle];
}

static UIView *NVScanForUnity(UIView *root) {
    if (!root) { return nil; }
    if (NVClassHas(root, @"UnityView")) { return root; }
    for (UIView *sv in root.subviews) {
        if (sv == gHomeView || sv == gBall || sv == gRouterView || sv.tag == 90213) { continue; }
        UIView *f = NVScanForUnity(sv);
        if (f) { return f; }
    }
    return nil;
}

static UIWindow *NVHostWindow(void) {
    if (gHostWindow && NVScanForUnity(gHostWindow)) { return gHostWindow; }
    UIWindow *key = nil, *first = nil;
    for (UIWindow *w in UIApplication.sharedApplication.windows) {
        if (!first) { first = w; }
        if (NVScanForUnity(w)) { return w; }
        if (w.isKeyWindow) { key = w; }
    }
    return key ?: first;
}

#pragma mark - 触摸重放

static void NVReplay(UIView *unity, UIWindow *win, CGPoint pt, UITouch *real, UIEvent *ev) {
    if (!unity) { return; }
    UITouch *t = real ?: [[UITouch alloc] init];
    @try {
        [t setValue:unity forKey:@"_view"];
        [t setValue:win forKey:@"_window"];
        [t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_locationInWindow"];
        [t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_previousLocationInWindow"];
        [t setValue:@(1) forKey:@"_tapCount"];
        [t setValue:@(NSProcessInfo.processInfo.systemUptime) forKey:@"_timestamp"];
    } @catch (NSException *e) {
        NVLog(@"触摸字段写入失败 %@", e.reason);
    }
    NSSet *set = [NSSet setWithObject:t];
    @try {
        [t setValue:@(UITouchPhaseBegan) forKey:@"_phase"];
        [unity touchesBegan:set withEvent:ev];
        [t setValue:[NSValue valueWithCGPoint:CGPointMake(pt.x + 0.5, pt.y + 0.5)] forKey:@"_previousLocationInWindow"];
        [t setValue:@(UITouchPhaseMoved) forKey:@"_phase"];
        [unity touchesMoved:set withEvent:ev];
        [t setValue:@(UITouchPhaseEnded) forKey:@"_phase"];
        [unity touchesEnded:set withEvent:ev];
        NVLog(@"replay %.0f,%.0f %@", pt.x, pt.y, real ? @"realTouch" : @"fakeTouch");
    } @catch (NSException *e) {
        NVLog(@"replay 异常 %@", e.reason);
    }
}

static CGPoint NVFrac(CGPoint f) {
    CGSize s = gHostWindow ? gHostWindow.bounds.size : UIScreen.mainScreen.bounds.size;
    return CGPointMake(s.width * f.x, s.height * f.y);
}

static void NVPlayEnter(BOOL importFlow, UITouch *touch, UIEvent *event) {
    if (gBusy) { return; }
    gBusy = YES;
    UIView *unity = gUnityView;
    UIWindow *win = gHostWindow;
    CGPoint cancelPt = NVFrac(CGPointMake(0.3256, 0.5991));
    CGPoint target = importFlow ? NVFrac(CGPointMake(0.7496, 0.1692)) : NVFrac(CGPointMake(0.2496, 0.1732));
    NVHUD(importFlow ? @"正在打开导入…" : @"正在打开编辑器…");
    NVLog(@"进入流程 import=%d unity=%@", importFlow, NSStringFromClass(unity.class));

    dispatch_async(dispatch_get_main_queue(), ^{
        NVReplay(unity, win, cancelPt, touch, event);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVReplay(unity, win, target, touch, event);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                NVReplay(unity, win, target, nil, nil);
            });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.70 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                gBusy = NO;
                if (gHomeView) { gHomeView.hidden = YES; }
                if (gRouterView) { gRouterView.hidden = YES; }
                if (gBall) { gBall.hidden = NO; [gHostWindow bringSubviewToFront:gBall]; }
            });
        });
    });
}

#pragma mark - 触摸路由

@interface NVRouteView : UIView
@property (nonatomic, assign) CGRect cardRect;
@property (nonatomic, assign) CGRect importRect;
- (void)manualMode;
@end

@implementation NVRouteView {
    UITouch *_touch;
    UIEvent *_event;
    CGPoint _downPoint;
    BOOL _longFired;
    NSTimer *_longTimer;
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return YES;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    _touch = touches.anyObject;
    _event = event;
    _downPoint = [_touch locationInView:self];
    _longFired = NO;
    [_longTimer invalidate];
    __weak NVRouteView *weakSelf = self;
    _longTimer = [NSTimer scheduledTimerWithTimeInterval:0.7 repeats:NO block:^(NSTimer *t) {
        NVRouteView *ss = weakSelf;
        if (!ss) { return; }
        if (ss->_longFired) { return; }
        if (CGRectContainsPoint(ss.cardRect, ss->_downPoint) ||
            CGRectContainsPoint(ss.importRect, ss->_downPoint)) {
            ss->_longFired = YES;
            [ss manualMode];
        }
    }];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint p = [touches.anyObject locationInView:self];
    if (hypot(p.x - _downPoint.x, p.y - _downPoint.y) > 14) { [_longTimer invalidate]; }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [_longTimer invalidate];
    if (_longFired) { return; }
    UITouch *t = touches.anyObject;
    CGPoint p = [t locationInView:self];
    if (CGRectContainsPoint(self.cardRect, p)) {
        NVLog(@"卡片被点 %.0f,%.0f", p.x, p.y);
        NVPlayEnter(NO, t, event);
    } else if (CGRectContainsPoint(self.importRect, p)) {
        NVLog(@"导入被点 %.0f,%.0f", p.x, p.y);
        NVPlayEnter(YES, t, event);
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [_longTimer invalidate];
}

- (void)manualMode {
    NVLog(@"手动模式");
    NVHUD(@"手动模式：直接在 Unity 界面操作");
    if (gHomeView) { gHomeView.hidden = YES; }
    self.hidden = YES;
    if (gBall) { gBall.hidden = NO; [gHostWindow bringSubviewToFront:gBall]; }
}
@end

#pragma mark - 首页挂载

@interface NVBallHost : NSObject
@end
@implementation NVBallHost
- (void)tap:(id)sender { NVOverlayShowHome(); }
@end
static NVBallHost *gBallHost = nil;

static void NVEnsureBall(void) {
    if (gBall || !gHostWindow) { return; }
    CGFloat safeTop = gHostWindow.safeAreaInsets.top > 0 ? gHostWindow.safeAreaInsets.top : 47;
    CGFloat W = gHostWindow.bounds.size.width;
    gBallHost = [NVBallHost new];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(W - 40, safeTop + 6, 30, 30);
    b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
    b.layer.cornerRadius = 15;
    [b setTitle:@"\u2302" forState:UIControlStateNormal];
    [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.85] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [b addTarget:gBallHost action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    b.hidden = NO;
    [gHostWindow addSubview:b];
    gBall = b;
}

static void NVAttach(void) {
    if (gHomeView) { return; }
    UIWindow *w = NVHostWindow();
    UIView *uv = w ? NVScanForUnity(w) : nil;
    if (!uv) {
        gAttachTries++;
        if (gAttachTries < 30) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ NVAttach(); });
        } else {
            NVLog(@"挂载失败：找不到 UnityView");
        }
        return;
    }
    gHostWindow = w;
    gUnityView = uv;

    Class f = NSClassFromString(@"NVShell.NVOverlayFactory") ?: NSClassFromString(@"NVOverlayFactory");
    UIViewController *vc = [f performSelector:@selector(makeViewController)];
    if (!vc) { NVLog(@"overlay factory 缺失"); return; }

    vc.view.frame = w.bounds;
    vc.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    vc.view.backgroundColor = UIColor.whiteColor;
    vc.view.userInteractionEnabled = NO;
    [w addSubview:vc.view];
    gHomeView = vc.view;

    CGFloat safeTop = w.safeAreaInsets.top > 0 ? w.safeAreaInsets.top : 47;
    CGFloat W = w.bounds.size.width;
    CGFloat cardTop = safeTop + 64;

    NVRouteView *r = [[NVRouteView alloc] initWithFrame:w.bounds];
    r.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    r.backgroundColor = UIColor.clearColor;
    r.cardRect = CGRectMake(20, cardTop, W - 40, 195);
    r.importRect = CGRectMake(W * 0.50, cardTop + 195 + 14, W * 0.50 - 16, 46);
    [w addSubview:r];
    gRouterView = r;
    NVLog(@"route card %@ import %@", NSStringFromCGRect(r.cardRect), NSStringFromCGRect(r.importRect));

    NVEnsureBall();
    if (gBall) { gBall.hidden = YES; }
    NVLog(@"首页挂载完成 %.0fx%.0f unity=%@", W, w.bounds.size.height, NSStringFromClass(uv.class));
    NVHUD(@"NV MAX v23 · 点卡片进入");
}

#pragma mark - 对外接口

void NVOverlayInstall(void) {
    if (gHomeView) { gHomeView.hidden = NO; return; }
    gHostWindow = NVHostWindow();
    NVWakeUnity();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gHostWindow = NVHostWindow();
        gUnityView = gHostWindow ? NVScanForUnity(gHostWindow) : nil;
        NVWakeUnity();
        NVStartDiag();
    });
    // 前 12 秒纯 Unity（带诊断条），之后才盖首页
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVStopDiag();
        NVAttach();
        for (double t = 0.8; t <= 3.5; t += 0.9) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                NVReplay(gUnityView, gHostWindow, NVFrac(CGPointMake(0.3256, 0.5991)), nil, nil);
            });
        }
    });
}

void NVOverlayShowHome(void) {
    if (!gHomeView) { NVOverlayInstall(); return; }
    gHomeView.hidden = NO;
    gRouterView.hidden = NO;
    gBusy = NO;
    if (gBall) { gBall.hidden = YES; }
    [gHostWindow bringSubviewToFront:gHomeView];
    [gHostWindow bringSubviewToFront:gRouterView];
}

void NVOverlayHideHome(void) {
    if (gHomeView) { gHomeView.hidden = YES; }
    if (gRouterView) { gRouterView.hidden = YES; }
    if (gBall) { gBall.hidden = NO; [gHostWindow bringSubviewToFront:gBall]; }
}

void NVDismissDialog(void) {}

void NVOverlayEnterEditor(void) { NVPlayEnter(NO, nil, nil); }
void NVOverlayEnterImport(void) { NVPlayEnter(YES, nil, nil); }
