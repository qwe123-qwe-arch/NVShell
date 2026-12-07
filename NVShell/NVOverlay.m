#import "NVOverlay.h"
#import <stdarg.h>

// v21: 首页不再自建 UIWindow，而是直接挂到 Unity 所在的窗口（LiveContainer 下更可靠）；
// 点击改为走 UIApplication sendEvent:（真实事件管线），失败才回退到直接 touchesBegan。

static UIView *gHomeView = nil;
static UIButton *gBall = nil;
static UIWindow *gHostWindow = nil;
static int gAttachTries = 0;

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

static void NVToast(NSString *text) {
    UIWindow *w = gHostWindow;
    if (!w) { return; }
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, w.bounds.size.height - 92, w.bounds.size.width - 32, 40)];
    l.text = text;
    l.font = [UIFont systemFontOfSize:11];
    l.textColor = UIColor.whiteColor;
    l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.72];
    l.textAlignment = NSTextAlignmentCenter;
    l.numberOfLines = 2;
    l.layer.cornerRadius = 8;
    l.clipsToBounds = YES;
    l.tag = 90210;
    l.userInteractionEnabled = NO;
    [[w viewWithTag:90210] removeFromSuperview];
    [w addSubview:l];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [l removeFromSuperview]; });
}

#pragma mark - 查找 Unity 视图 / 窗口

static BOOL NVClassHas(UIView *v, NSString *needle) {
    return [NSStringFromClass(v.class) containsString:needle];
}

static UIView *NVScanForUnity(UIView *root) {
    if (!root) { return nil; }
    if (NVClassHas(root, @"UnityView")) { return root; }
    for (UIView *sv in root.subviews) {
        if (sv == gHomeView) { continue; }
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

static UIView *NVUnityView(UIWindow *w) {
    return NVScanForUnity(w);
}

#pragma mark - 触摸注入

static UITouch *NVMakeTouch(UIView *v, UIWindow *w, CGPoint pt) {
    UITouch *t = [[UITouch alloc] init];
    @try {
        [t setValue:v forKey:@"_view"];
        [t setValue:w forKey:@"_window"];
        [t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_locationInWindow"];
        [t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_previousLocationInWindow"];
        [t setValue:@(1) forKey:@"_tapCount"];
        [t setValue:@(NSProcessInfo.processInfo.systemUptime) forKey:@"_timestamp"];
        [t setValue:@(0) forKey:@"_touchFlags"];
        [t setValue:@(UITouchPhaseBegan) forKey:@"_phase"];
    } @catch (NSException *e) {
        NVLog(@"touch kvc 异常 %@", e.reason);
    }
    return t;
}

static void NVLegacyTap(UIView *uv, UIWindow *win, CGPoint pt) {
    UITouch *t = NVMakeTouch(uv, win, pt);
    @try {
        [t setValue:@(UITouchPhaseBegan) forKey:@"_phase"];
        [uv touchesBegan:[NSSet setWithObject:t] withEvent:nil];
        [t setValue:@(UITouchPhaseMoved) forKey:@"_phase"];
        [uv touchesMoved:[NSSet setWithObject:t] withEvent:nil];
        [t setValue:@(UITouchPhaseEnded) forKey:@"_phase"];
        [uv touchesEnded:[NSSet setWithObject:t] withEvent:nil];
        NVLog(@"legacy tap 已发送 %.0f,%.0f", pt.x, pt.y);
    } @catch (NSException *e) {
        NVLog(@"legacy tap 异常 %@", e.reason);
    }
}

static BOOL NVPostTap(CGPoint pt) {
    UIWindow *win = NVHostWindow();
    if (!win) { NVLog(@"无窗口"); return NO; }
    UIView *uv = NVUnityView(win);
    if (!uv) { NVLog(@"无 UnityView，跳过 %.0f,%.0f", pt.x, pt.y); return NO; }
    gHostWindow = win;

    UITouch *t = NVMakeTouch(uv, win, pt);
    BOOL sent = YES;
    @try {
        NSArray *phases = @[@(UITouchPhaseBegan), @(UITouchPhaseMoved), @(UITouchPhaseEnded)];
        for (NSNumber *ph in phases) {
            [t setValue:ph forKey:@"_phase"];
            UIEvent *ev = [[UIEvent alloc] init];
            [ev setValue:[NSMutableSet setWithObject:t] forKey:@"_touches"];
            [UIApplication.sharedApplication sendEvent:ev];
        }
    } @catch (NSException *e) {
        NVLog(@"sendEvent 异常 %@", e.reason);
        sent = NO;
    }
    if (!sent) { NVLegacyTap(uv, win, pt); }

    NSString *desc = [NSString stringWithFormat:@"tap %.0f,%.0f -> %@", pt.x, pt.y, NSStringFromClass(uv.class)];
    NVLog(@"%@ (%@)", desc, sent ? @"sendEvent" : @"legacy");
    NVToast(desc);
    return sent;
}

static void NVTapFrac(double fx, double fy) {
    UIWindow *win = NVHostWindow();
    if (!win) { return; }
    CGSize s = win.bounds.size;
    NVPostTap(CGPointMake(s.width * fx, s.height * fy));
}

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
    UIView *uv = w ? NVUnityView(w) : nil;
    if (!uv) {
        gAttachTries++;
        if (gAttachTries < 25) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ NVAttach(); });
        } else {
            NVLog(@"挂载失败：找不到 UnityView");
        }
        return;
    }
    gHostWindow = w;

    Class f = NSClassFromString(@"NVShell.NVOverlayFactory") ?: NSClassFromString(@"NVOverlayFactory");
    UIViewController *vc = [f performSelector:@selector(makeViewController)];
    if (!vc) { NVLog(@"overlay factory 缺失"); return; }

    vc.view.frame = w.bounds;
    vc.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    vc.view.backgroundColor = UIColor.whiteColor;
    [w addSubview:vc.view];
    gHomeView = vc.view;

    if (!gBall) {
        gBallHost = [NVBallHost new];
        CGFloat top = w.safeAreaInsets.top + 6;
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(w.bounds.size.width - 40, top, 30, 30);
        b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
        b.layer.cornerRadius = 15;
        [b setTitle:@"\u2302" forState:UIControlStateNormal];
        [b setTitleColor:[UIColor colorWithWhite:1 alpha:0.85] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [b addTarget:gBallHost action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
        b.hidden = YES;
        b.tag = 90211;
        [w addSubview:b];
        gBall = b;
    }
    NVLog(@"首页已挂载 %.0fx%.0f, unity=%@", w.bounds.size.width, w.bounds.size.height, NSStringFromClass(uv.class));
    NVToast(@"NV MAX v21 已启动");
}

#pragma mark - 对外接口

void NVOverlayInstall(void) {
    if (gHomeView) { gHomeView.hidden = NO; return; }
    // 先关公告（此时首页还没盖上去，事件能落到 Unity），再挂首页
    NVTapFrac(0.3256, 0.5991);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ NVTapFrac(0.3256, 0.5991); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.10 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ NVTapFrac(0.3256, 0.5991); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.80 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ NVAttach(); });
}

void NVOverlayShowHome(void) {
    NVOverlayInstall();
    if (!gHomeView) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ NVOverlayShowHome(); });
        return;
    }
    gHomeView.hidden = NO;
    gBall.hidden = YES;
    [gHostWindow bringSubviewToFront:gHomeView];
}

void NVOverlayHideHome(void) {
    if (gHomeView) { gHomeView.hidden = YES; }
    if (gBall) { gBall.hidden = NO; [gHostWindow bringSubviewToFront:gBall]; }
}

void NVDismissDialog(void) {
    NVTapFrac(0.3256, 0.5991);
}

static void NVRunSequence(double fx, double fy) {
    if (gHomeView) { gHomeView.hidden = YES; }
    if (gBall) { gBall.hidden = YES; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.20 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVTapFrac(fx, fy);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.14 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ NVTapFrac(fx, fy); });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.80 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVTapFrac(0.3256, 0.5991);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.20 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ NVTapFrac(0.3256, 0.5991); });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.40 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NVTapFrac(fx, fy);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVTapFrac(fx, fy);
            if (gBall) { gBall.hidden = NO; [gHostWindow bringSubviewToFront:gBall]; }
        });
    });
}

void NVOverlayEnterEditor(void) {
    NVRunSequence(0.2496, 0.1732);
}

void NVOverlayEnterImport(void) {
    NVRunSequence(0.7496, 0.1692);
}
