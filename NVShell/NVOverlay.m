#import "NVOverlay.h"
#import <stdarg.h>
static UIWindow *gHomeWindow = nil;
static void NVLog(NSString *fmt, ...) {
va_list args;
va_start(args, fmt);
NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
va_end(args);
NSLog(@"[NV] %@", msg);
NSString *path = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject
stringByAppendingPathComponent:@"nv_tap.log"];
NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
if (!fh) { [@"" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
fh = [NSFileHandle fileHandleForWritingAtPath:path]; }
NSDateFormatter *df = [NSDateFormatter new];
df.dateFormat = @"HH:mm:ss";
NSString *line = [NSString stringWithFormat:@"%@ %@\n", [df stringFromDate:NSDate.date], msg];
[fh seekToEndOfFile];
[fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
[fh closeFile];
}
static void NVToast(NSString *text) {
if (!gHomeWindow) { return; }
UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, gHomeWindow.bounds.size.height - 88, gHomeWindow.bounds.size.width - 32, 40)];
l.text = text;
l.font = [UIFont systemFontOfSize:11];
l.textColor = UIColor.whiteColor;
l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.7];
l.textAlignment = NSTextAlignmentCenter;
l.numberOfLines = 2;
l.layer.cornerRadius = 8;
l.clipsToBounds = YES;
l.tag = 90210;
[[gHomeWindow viewWithTag:90210] removeFromSuperview];
[gHomeWindow addSubview:l];
}
static UIWindow *gBallWindow = nil;
@interface NVOverlayWindow : UIWindow
@property (nonatomic, assign) CGRect passRect;
@end
@implementation NVOverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
if (!CGRectIsEmpty(self.passRect) && CGRectContainsPoint(self.passRect, point)) {
return nil;
}
return [super hitTest:point withEvent:event];
}
@end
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
w = [[NVOverlayWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
break;
}
}
}
if (!w) { w = [[NVOverlayWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; }
return w;
}
static UIView *NVFindTouchView(UIWindow *win, CGPoint pt) {
UIView *hit = [win hitTest:pt withEvent:nil];
UIView *v = hit;
while (v) {
NSString *cn = NSStringFromClass(v.class);
if ([cn containsString:@"UnityView"]) { return v; }
v = v.superview;
}
return hit;
}
static UITouch *NVMakeTouch(UIView *view, UIWindow *win, CGPoint pt, UITouchPhase phase) {
UITouch *t = [[UITouch alloc] init];
@try {
[t setValue:view forKey:@"_view"];
[t setValue:win forKey:@"_window"];
[t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_locationInWindow"];
[t setValue:[NSValue valueWithCGPoint:pt] forKey:@"_previousLocationInWindow"];
[t setValue:@(phase) forKey:@"_phase"];
[t setValue:@(1) forKey:@"_tapCount"];
[t setValue:@(NSProcessInfo.processInfo.systemUptime) forKey:@"_timestamp"];
[t setValue:@(0) forKey:@"_touchFlags"];
} @catch (NSException *e) {
NSLog(@"[NV] touch build exception %@", e);
}
return t;
}
static BOOL NVTapAt(CGPoint pt) {
UIWindow *win = NVUnityWindow();
if (!win) { NSLog(@"[NV] no unity window"); return NO; }
UIView *view = NVFindTouchView(win, pt);
if (!view) {
NVLog(@"no hit view at %.0f,%.0f", pt.x, pt.y);
NVToast([NSString stringWithFormat:@"tap %.0f,%.0f：没有命中视图", pt.x, pt.y]);
return NO;
}
NVLog(@"tap %.0f,%.0f -> %@", pt.x, pt.y, NSStringFromClass(view.class));
NVToast([NSString stringWithFormat:@"tap %.0f,%.0f -> %@", pt.x, pt.y, NSStringFromClass(view.class)]);
UIEvent *ev = nil;
@try { ev = [[UIEvent alloc] init]; } @catch (NSException *e) { ev = nil; }
@try {
UITouch *t = NVMakeTouch(view, win, pt, UITouchPhaseBegan);
[view touchesBegan:[NSSet setWithObject:t] withEvent:ev];
} @catch (NSException *e) {
NVLog(@"began exception %@", e);
NVToast([NSString stringWithFormat:@"began 异常 %@", e.reason]);
return NO;
}
UITouch *t2 = NVMakeTouch(view, win, pt, UITouchPhaseMoved);
@try { [view touchesMoved:[NSSet setWithObject:t2] withEvent:ev]; } @catch (NSException *e) {}
UITouch *t3 = NVMakeTouch(view, win, pt, UITouchPhaseEnded);
@try { [view touchesEnded:[NSSet setWithObject:t3] withEvent:ev]; } @catch (NSException *e) {
NSLog(@"[NV] ended exception %@", e);
}
return YES;
}
static void NVTapFraction(double fx, double fy, int count, double gap) {
UIWindow *win = NVUnityWindow();
if (!win) { return; }
CGSize s = win.bounds.size;
CGPoint pt = CGPointMake(s.width * fx, s.height * fy);
for (int i = 0; i < count; i++) {
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((gap * i) * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVTapAt(pt);
});
}
}
@interface NVBallVC : UIViewController
@end
@implementation NVBallVC
- (void)viewDidLoad {
[super viewDidLoad];
self.view.backgroundColor = UIColor.clearColor;
UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
b.backgroundColor = [UIColor colorWithWhite:0 alpha:0.30];
b.layer.cornerRadius = 15;
[b setTitle:@"\u2302" forState:UIControlStateNormal];
[b setTitleColor:[UIColor colorWithWhite:1 alpha:0.85] forState:UIControlStateNormal];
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
((NVOverlayWindow *)w).passRect = CGRectMake(40, 129, 52, 52);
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
void NVDismissDialog(void) {
NVTapFraction(0.3256, 0.5991, 1, 0.2);
}
void NVOverlayEnterEditor(void) {
NVTapFraction(0.2496, 0.1732, 2, 0.16);
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVTapFraction(0.3256, 0.5991, 2, 0.20);
});
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.10 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVTapFraction(0.2496, 0.1732, 2, 0.16);
});
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.90 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVOverlayHideHome();
});
}
void NVOverlayEnterImport(void) {
NVTapFraction(0.7496, 0.1692, 2, 0.16);
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVTapFraction(0.3256, 0.5991, 2, 0.20);
});
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.10 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVTapFraction(0.7496, 0.1692, 2, 0.16);
});
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.90 * NSEC_PER_SEC)),
dispatch_get_main_queue(), ^{
NVOverlayHideHome();
});
}