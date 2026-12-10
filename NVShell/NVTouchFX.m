#import "NVTouchFX.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static char kNVFXKey;
static UIWindow *gFXWin = nil;

static UIWindowScene *NVFXScene(void) {
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) {
            UISceneActivationState st = s.activationState;
            if (st == UISceneActivationStateForegroundActive ||
                st == UISceneActivationStateForegroundInactive) {
                return (UIWindowScene *)s;
            }
        }
    }
    return nil;
}

// 透明覆盖窗：只用来画波纹，userInteractionEnabled=NO 不拦触摸
static UIWindow *NVFXOverlayWindow(void) {
    if (gFXWin) return gFXWin;
    UIWindowScene *scene = NVFXScene();
    if (!scene) return nil;
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:scene];
    w.frame = scene.coordinateSpace.bounds;
    w.windowLevel = UIWindowLevelNormal + 19;
    w.backgroundColor = [UIColor clearColor];
    w.rootViewController = [[UIViewController alloc] init];
    w.rootViewController.view.backgroundColor = [UIColor clearColor];
    w.rootViewController.view.userInteractionEnabled = NO;
    w.hidden = NO;
    gFXWin = w;
    return w;
}

static void NVRippleAt(CGPoint p) {
    UIWindow *w = NVFXOverlayWindow();
    if (!w) return;

    CGFloat d = 64.0;
    CGRect box = CGRectMake(0, 0, d, d);

    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = box;
    ring.position = p;
    ring.path = [UIBezierPath bezierPathWithOvalInRect:box].CGPath;
    ring.fillColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.18].CGColor;
    ring.strokeColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.95].CGColor;
    ring.lineWidth = 2.0;

    [w.rootViewController.view.layer addSublayer:ring];

    CABasicAnimation *sc = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    sc.fromValue = @(0.18);
    sc.toValue = @(1.0);
    CABasicAnimation *fa = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fa.fromValue = @(1.0);
    fa.toValue = @(0.0);
    CAAnimationGroup *grp = [CAAnimationGroup animation];
    grp.animations = [NSArray arrayWithObjects:sc, fa, nil];
    grp.duration = 0.42;
    grp.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    grp.removedOnCompletion = YES;
    [ring addAnimation:grp forKey:@"nvfx"];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [ring removeFromSuperlayer];
    });

    UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gen prepare];
    [gen impactOccurred];
}

@interface NVTouchFXHandler : NSObject <UIGestureRecognizerDelegate>
- (void)attachWindow:(UIWindow *)w;
@end

@implementation NVTouchFXHandler

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

- (void)onTap:(UITapGestureRecognizer *)g {
    UIView *v = g.view;
    if (!v) return;
    CGPoint p = [g locationInView:v];
    UIWindow *overlay = NVFXOverlayWindow();
    CGPoint pw = p;
    if (overlay) {
        pw = [v convertPoint:p toWindow:overlay];
    }
    NVRippleAt(pw);
}

- (void)attachWindow:(UIWindow *)w {
    if (!w || gFXWin == w) return;
    if (objc_getAssociatedObject(w, &kNVFXKey)) return;
    objc_setAssociatedObject(w, &kNVFXKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap:)];
    t.cancelsTouchesInView = NO;
    t.delaysTouchesBegan = NO;
    t.delaysTouchesEnded = NO;
    t.delegate = self;
    [w addGestureRecognizer:t];
    NSLog(@"NV: fx attached to %@", NSStringFromClass(w.class));
}

@end

static NVTouchFXHandler *gFX = nil;

static void NVFXScan(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return;
    NVFXOverlayWindow();
    for (UIWindow *w in app.windows) {
        [gFX attachWindow:w];
    }
    if (@available(iOS 13.0, *)) {
        for (UIScene *s in app.connectedScenes) {
            if (![s isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                [gFX attachWindow:w];
            }
        }
    }
}

void NVTouchFXInstall(void) {
    if (gFX) return;
    gFX = [[NVTouchFXHandler alloc] init];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeKeyNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                   usingBlock:^(NSNotification *note) {
        id obj = note.object;
        if ([obj isKindOfClass:[UIWindow class]]) {
            [gFX attachWindow:(UIWindow *)obj];
        }
    }];
    NVFXScan();
    for (int i = 1; i <= 30; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVFXScan();
        });
    }
    NSLog(@"NV: touch fx installed");
}
