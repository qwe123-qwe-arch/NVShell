#import "NVTouchFX.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static char kNVFXKey;

static void NVRippleAt(CGPoint p, UIWindow *w) {
    if (!w) return;
    CGFloat d = 64.0;
    CGRect box = CGRectMake(0, 0, d, d);

    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = box;
    ring.position = p;
    ring.path = [UIBezierPath bezierPathWithOvalInRect:box].CGPath;
    ring.fillColor = [UIColor clearColor].CGColor;
    ring.strokeColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.9].CGColor;
    ring.lineWidth = 2.0;

    [w.layer addSublayer:ring];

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
    UIWindow *win = v.window;
    if (!win) win = (UIWindow *)v;
    NVRippleAt(p, win);
}

- (void)attachWindow:(UIWindow *)w {
    if (!w || objc_getAssociatedObject(w, &kNVFXKey)) return;
    objc_setAssociatedObject(w, &kNVFXKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap:)];
    t.cancelsTouchesInView = NO;
    t.delaysTouchesBegan = NO;
    t.delaysTouchesEnded = NO;
    t.delegate = self;
    [w addGestureRecognizer:t];
}

@end

static NVTouchFXHandler *gFX = nil;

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
    UIApplication *app = [UIApplication sharedApplication];
    if (app) {
        for (UIWindow *w in app.windows) {
            [gFX attachWindow:w];
        }
    }
    NSLog(@"NV: touch fx installed");
}
