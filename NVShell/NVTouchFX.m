#import "NVTouchFX.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

// 全局点击动画：任意位置按下都从触点扩散一个圆环，不拦截原有事件。
static void NVRippleAt(CGPoint p, UIWindow *w) {
    CGFloat d = 64.0;
    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = CGRectMake(0, 0, d, d);
    ring.position = p;
    ring.path = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)].CGPath;
    ring.fillColor = [UIColor clearColor].CGColor;
    ring.strokeColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.9].CGColor;
    ring.lineWidth = 2.0;
    ring.opacity = 0.0;

    CAShapeLayer *fill = [CAShapeLayer layer];
    fill.frame = ring.frame;
    fill.path = ring.path;
    fill.fillColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.22].CGColor;
    fill.opacity = 0.0;

    CALayer *host = w.layer;
    [host addSublayer:fill];
    [host addSublayer:ring];

    CABasicAnimation *sc = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    sc.fromValue = @(0.18);
    sc.toValue = @(1.0);
    CABasicAnimation *fa = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fa.fromValue = @(1.0);
    fa.toValue = @(0.0);

    CAAnimationGroup *g1 = [CAAnimationGroup animation];
    g1.animations = @[sc, fa];
    g1.duration = 0.42;
    g1.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    g1.removedOnCompletion = YES;

    [ring addAnimation:g1 forKey:@"ripple"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [ring removeFromSuperlayer];
        [fill removeFromSuperlayer];
    });

    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h prepare];
    [h impactOccurred];
}

@interface NVTouchFXHandler : NSObject <UIGestureRecognizerDelegate>
@end

@implementation NVTouchFXHandler

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o {
    return YES;
}

- (void)tap:(UITapGestureRecognizer *)g {
    UIView *v = g.view;
    if (!v) return;
    CGPoint p = [g locationInView:v];
    NVRippleAt(p, v.window ?: (UIWindow *)v);
}

- (void)attach:(UIWindow *)w {
    if (!w) return;
    for (UIGestureRecognizer *g in w.gestureRecognizers ?: @[]) {
        if ([g isKindOfClass:[UITapGestureRecognizer class]] && g.name && [g.name isEqualToString:@"NVFX"]) return;
    }
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap:)];
    t.cancelsTouchesInView = NO;
    t.delaysTouchesBegan = NO;
    t.delaysTouchesEnded = NO;
    t.delegate = self;
    t.name = @"NVFX";
    [w addGestureRecognizer:t];
}

@end

static NVTouchFXHandler *gHandler = nil;

void NVTouchFXInstall(void) {
    if (gHandler) return;
    gHandler = [[NVTouchFXHandler alloc] init];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeKeyNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        [gHandler attach:(UIWindow *)n.object];
    }];
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        [gHandler attach:w];
    }
    NSLog(@"NV: touch fx installed");
}
