#import "NVTouchFX.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static char kBegKey;
static void (*gOrigSendEvent)(id, SEL, UIEvent *) = NULL;

static void NVRipple(CGPoint p, UIWindow *w) {
    if (!w) return;

    CGFloat d = 64.0;
    CGRect box = CGRectMake(0, 0, d, d);

    CAShapeLayer *ring = [CAShapeLayer layer];
    ring.frame = box;
    ring.position = p;
    ring.path = [UIBezierPath bezierPathWithOvalInRect:box].CGPath;
    ring.fillColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.16].CGColor;
    ring.strokeColor = [UIColor colorWithRed:0.24 green:0.54 blue:0.98 alpha:0.95].CGColor;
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

// 不装手势、不加覆盖窗：只旁路 sendEvent，事件流完全不动
static void NVSwizzledSendEvent(UIWindow *self, SEL _cmd, UIEvent *event) {
    if (gOrigSendEvent) { gOrigSendEvent(self, _cmd, event); }

    if (event.type != UIEventTypeTouches) { return; }

    for (UITouch *t in event.allTouches) {
        if (t.phase == UITouchPhaseBegan) {
            CGPoint p = [t locationInView:self];
            objc_setAssociatedObject(t, &kBegKey, [NSValue valueWithCGPoint:p], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (t.phase == UITouchPhaseEnded) {
            NSValue *v = objc_getAssociatedObject(t, &kBegKey);
            objc_setAssociatedObject(t, &kBegKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CGPoint p = [t locationInView:self];
            if (v) {
                CGPoint b = v.CGPointValue;
                if (hypot(p.x - b.x, p.y - b.y) > 26) { continue; }  // 拖动不算点击
            }
            NVRipple(p, self);
        }
    }
}

void NVTouchFXInstall(void) {
    static BOOL done = NO;
    if (done) { return; }
    done = YES;
    Method m = class_getInstanceMethod([UIWindow class], @selector(sendEvent:));
    if (!m) { return; }
    gOrigSendEvent = (void (*)(id, SEL, UIEvent *))method_getImplementation(m);
    method_setImplementation(m, (IMP)NVSwizzledSendEvent);
    NSLog(@"NV: touch fx via sendEvent (no interception)");
}
