#import "NVOverlay.h"
static UIWindow *gHomeWindow = nil;
static UIWindow *gBallWindow = nil;
static UIWindow *NVUnityWindow(void) {
UIWindow *fallback = nil;
for (UIWindow *w in UIApplication.sharedApplication.windows) {
if (w == gHomeWindow || w == gBallWindow) { continue; }
if (!fallback) { fallback = w; }
if (w.isKeyWindow) { return w; }
}
return fallback;
}
static UIWindow *NVMakeWindow(void) {
UIWindow *w = nil;
if (@available(iOS 13.0, *)) {
for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
if ([sc isKindOfClass:[UIWindowScene class]]) {
w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)sc];
break;
}
}
}
if (!w) { w = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; }
return w;
}
static void NVPostTap(UIView *target, UIWindow *win, CGPoint pt, UITouchPhase phase) {
UITouch *t = [[UITouch alloc] init];
@try {
[t setValue:target forKey:@"view"];
[t setValue:win forKey:@"window"];
[t setValue:@(1) forKey:@"tapCount"];
[t setValue:@(phase) forKey:@"phase"];
[t setValue:@(1) forKey:@"saved"];
[t setValue:[NSValue valueWithCGPoint:pt] forKey:@"locationInWindow"];
[t setValue:[NSValue valueWithCGPoint:pt] forKey:@"previousLocationInWindow"];
if (phase == UITouchPhaseBegan) {
[target touchesBegan:[NSSet setWithObject:t] withEvent:nil];
} else if (phase == UITouchPhaseEnded) {
[target touchesEnded:[NSSet setWithObject:t] withEvent:nil];
}
} @catch (NSException *e) {
NSLog(@"[NV] tap exception: %@", e);
}
}
static void NVUnityTapFraction(double fx, double fy) {
UIWindow *win = NVUnityWindow();
if (!win) { NSLog(@"[NV] no unity window"); return; }
CGSize s = win.bounds.size;
CGPoint pt = CGPointMake(s.width * fx, s.height * fy);
UIView *target = [win hitTest:pt withEvent:nil];
if (!target) { target = win.rootViewController.view; }
if (!target) { return; }
NSLog(@"[NV] tap %@ at %@", NSStringFromCGPoint(pt), NSStringFromClass(target.class));
NVPostTap(target, win, pt, UITouchPhaseBegan);
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.07 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
NVPostTap(target, win, pt, UITouchPhaseEnded);
});
}
@interface NVBallVC : UIViewController
@end
@implementation NVBallVC
- (void)viewDidLoad {
[super viewDidLoad];
self.view.backgroundColor = UIColor.clearColor;
UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
b.layer.cornerRadius = 15;
[b setTitle:@"\u2302" forState:UIControlStateNormal];
[b setTitleColor:[UIColor colorWithWhite:1 alpha:0.82] forState:UIControlStateNormal];
b.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
[b addTarget:self action:@selector(nvShowHome) forControlEvents:UIControlEventTouchUpInside];
b.translatesAutoresizingMaskIntoConstraints = NO;
[self.view addSubview:b];
[NSLayoutConstraint activateConstraints:@[
[b.widthAnchor constraintEqualToConstant:30],
[b.heightAnchor constraintEqualToConstant:30],
[b.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],
[b.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8]
]];
}
- (void)nvShowHome { NVOverlayShowHome(); }
@end
static void NVEnsureBall(void) {
if (gBallWindow) { gBallWindow.hidden = NO; return; }
UIWindow *w = NVMakeWindow();
w.windowLevel = UIWindowLevelNormal + 900;
w.backgroundColor = UIColor.clearColor;
w.rootViewController = [NVBallVC new];
w.hidden = NO;
gBallWindow = w;
}
void NVOverlayInstall(void) {
if (gHomeWindow) { gHomeWindow.hidden = NO; return; }
Class f = NSClassFromString(@"NVShell.NVOverlayFactory") ?: NSClassFromString(@"NVOverlayFactory");
UIViewController *vc = [f performSelector:@selector(makeViewController)];
if (!vc) { NSLog(@"[NV] overlay factory missing"); return; }
UIWindow *w = NVMakeWindow();
w.windowLevel = UIWindowLevelNormal + 800;
w.backgroundColor = UIColor.whiteColor;
w.rootViewController = vc;
w.hidden = NO;
gHomeWindow = w;
NSLog(@"[NV] overlay installed");
}
void NVOverlayShowHome(void) {
NVOverlayInstall();
gHomeWindow.hidden = NO;
}
void NVOverlayHideHome(void) {
if (gHomeWindow) { gHomeWindow.hidden = YES; }
NVEnsureBall();
}
void NVOverlayEnterEditor(void) {
NVUnityTapFraction(0.2496, 0.1732);
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
NVOverlayHideHome();
});
}
void NVOverlayEnterImport(void) {
NVUnityTapFraction(0.7496, 0.1692);
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
NVOverlayHideHome();
});
}