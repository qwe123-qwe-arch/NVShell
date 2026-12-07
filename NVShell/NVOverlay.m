#import "NVOverlay.h"
#import <stdarg.h>

// v22 架构：
//  1. 浅色首页直接挂在 Unity 所在窗口里（同一 window），SwiftUI 只负责"画"，不接收触摸。
//  2. 首页上盖一个透明的 NVRouteView 负责分发：点卡片 -> 把用户这一下真实触摸"搬"到 Unity 的
//     按钮坐标上重放（优先用真实 UITouch，KVC 改 _locationInWindow），这样 Unity 拿到的是合法触摸对象。
//  3. 时序：先点公告「取消」(0.3256,0.5991)，0.55s 后点「开始创作」(0.2496,0.1732) / 「导入」(0.7496,0.1692)。
//  4. 卡片长按 0.7s = 手动模式：直接撤掉首页露出 Unity 真实界面，用户自己点。
//  5. 右上角 ⌂ 回首页。

static UIView *gHomeView = nil;
static UIView *gRouterView = nil;
static UIButton *gBall = nil;
static UIWindow *gHostWindow = nil;
static UIView *gUnityView = nil;
static UILabel *gHUD = nil;
static int gAttachTries = 0;
static BOOL gBusy = NO;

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

static UILabel *gBanner = nil;
static void NVBanner(NSString *text) {
    if (!gHostWindow) { return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gBanner) {
            CGRect b = gHostWindow.bounds;
            gBanner = [[UILabel alloc] initWithFrame:CGRectMake(0, gHostWindow.safeAreaInsets.top + 8, b.size.width, 24)];
            gBanner.font = [UIFont systemFontOfSize:11];
            gBanner.textColor = UIColor.whiteColor;
            gBanner.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
            gBanner.textAlignment = NSTextAlignmentCenter;
            gBanner.userInteractionEnabled = NO;
            gBanner.tag = 90212;
            gBanner.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        }
        gBanner.text = text;
        [gHostWindow addSubview:gBanner];
        [gHostWindow bringSubviewToFront:gBanner];
    });
}

#pragma mark - 找 Unity

static BOOL NVClassHas(UIView *v, NSString *needle) {
    return [NSStringFromClass(v.class) containsString:needle];
}

static UIView *NVScanForUnity(UIView *root) {
    if (!root) { return nil; }
    if (NVClassHas(root, @"UnityView")) { return root; }
    for (UIView *sv in root.subviews) {
        if (sv == gHomeView || sv == gBall || sv == gRouterView || sv.tag == 90212) { continue; }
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
    return YES;  // 首页整页吃掉触摸，避免误点到下面看不见的 Unity 列表
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    _touch = touches.anyObject;
    _event = event;
    _downPoint = [_touch locationInView:self];
    _longFired = NO;
    [_longTimer invalidate];
    _longTimer = [NSTimer scheduledTimerWithTimeInterval:0.7 repeats:NO block:^(NSTimer *t) {
        if (self->_longFired) { return; }
        if (CGRectContainsPoint(self.cardRect, self->_downPoint) ||
            CGRectContainsPoint(self.importRect, self->_downPoint)) {
            self->_longFired = YES;
            [self manualMode];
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
    vc.view.userInteractionEnabled = NO;   // 只画，不接触摸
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

    if (!gBall) {
        gBallHost = [NVBallHost new];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(W - 40, safeTop + 6, 30, 30);
        b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
        b.layer.cornerRadius = 15;
        [b setTitle:@"\u2302" forState:UIControlStateNormal];
        [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.85] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [b addTarget:gBallHost action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
        b.hidden = YES;
        [w addSubview:b];
        gBall = b;
    }
    NVLog(@"首页挂载完成 %.0fx%.0f unity=%@", W, w.bounds.size.height, NSStringFromClass(uv.class));
    NVHUD(@"NV MAX v22 · 点卡片进入");
}

#pragma mark - 对外接口

void NVOverlayInstall(void) {
    if (gHomeView) { gHomeView.hidden = NO; return; }
    gHostWindow = NVHostWindow();
    NVBanner(@"v22：先露 Unity 原界面 4.5 秒（若是黑屏请告诉我）");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [gBanner removeFromSuperview];
        gBanner = nil;
        NVAttach();
        // 首页盖上去之后，顺手把 Unity 的浮笙公告点掉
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

// 保留接口：不再启动自动注入，避免误点
void NVDismissDialog(void) {}

void NVOverlayEnterEditor(void) { NVPlayEnter(NO, nil, nil); }
void NVOverlayEnterImport(void) { NVPlayEnter(YES, nil, nil); }
