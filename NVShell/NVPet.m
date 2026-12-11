#import "NVPet.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>

static UIWindow *gPetWindow = nil;
static UIImageView *gPetView = nil;

static UIWindowScene *NVActiveScene(void) {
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

@interface NVPetController : NSObject
@property(nonatomic, strong) UIWindow *win;
@property(nonatomic, strong) UIImageView *pet;
@end

@implementation NVPetController

- (void)pan:(UIPanGestureRecognizer *)g {
    UIWindow *w = self.win;
    CGPoint t = [g translationInView:w];
    CGPoint c = w.center;
    c.x += t.x; c.y += t.y;
    [g setTranslation:CGPointZero inView:w];
    CGRect sc = w.windowScene ? w.windowScene.coordinateSpace.bounds : [UIScreen mainScreen].bounds;
    CGFloat hw = w.bounds.size.width / 2.0, hh = w.bounds.size.height / 2.0;
    c.x = MAX(hw + 4, MIN(sc.size.width - hw - 4, c.x));
    c.y = MAX(hh + 50, MIN(sc.size.height - hh - 30, c.y));
    w.center = c;
}

- (void)tap:(UITapGestureRecognizer *)g {
    [UIView animateWithDuration:0.15 animations:^{
        self.pet.transform = CGAffineTransformMakeScale(0.86, 0.86);
    } completion:^(BOOL f) {
        [UIView animateWithDuration:0.2 animations:^{
            self.pet.transform = CGAffineTransformIdentity;
        }];
    }];
}

- (void)longPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIViewController *root = self.win.rootViewController;
    if (root.presentedViewController) return;
    Class cls = NSClassFromString(@"NVWorldBridge");
    if (!cls) { NSLog(@"NV: world bridge missing"); return; }
    UIViewController *vc = ((id (*)(id, SEL))objc_msgSend)(cls, NSSelectorFromString(@"makeVC"));
    if (vc) [root presentViewController:vc animated:YES completion:nil];
}

- (void)bob {
    [UIView animateWithDuration:1.15 delay:0.2 options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAutoreverse | UIViewAnimationOptionRepeat animations:^{
        self.pet.transform = CGAffineTransformMakeTranslation(0, -7);
    } completion:nil];
}

@end

static NVPetController *gCtl = nil;

static NSString *NVPetCachePath(void) {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    return [dir stringByAppendingPathComponent:@"nv_pet.png"];
}

static void NVPetShow(UIImage *img) {
    if (gCtl || !img) return;

    UIWindowScene *scene = NVActiveScene();
    if (!scene) {
        NSLog(@"NV: pet defers, no active scene");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NVPetShow(img);
        });
        return;
    }

    CGRect sc = scene.coordinateSpace.bounds;
    CGFloat wpt = 118.0;
    CGFloat hpt = wpt * img.size.height / img.size.width;

    NVPetController *c = [[NVPetController alloc] init];

    UIWindow *win = [[UIWindow alloc] initWithWindowScene:scene];
    win.frame = CGRectMake(0, 0, wpt, hpt);
    win.windowLevel = UIWindowLevelNormal + 20;
    win.backgroundColor = [UIColor clearColor];
    win.rootViewController = [[UIViewController alloc] init];
    win.rootViewController.view.backgroundColor = [UIColor clearColor];

    CGFloat safeBottom = 0;
    if (@available(iOS 11.0, *)) { safeBottom = scene.keyWindow.safeAreaInsets.bottom; }
    CGFloat cx = sc.size.width - wpt / 2 - 10;
    CGFloat cy = sc.size.height - hpt / 2 - safeBottom - 96;
    win.center = CGPointMake(cx, cy);
    win.hidden = NO;

    UIImageView *iv = [[UIImageView alloc] initWithImage:img];
    iv.frame = win.bounds;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = YES;
    [win.rootViewController.view addSubview:iv];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:c action:@selector(pan:)];
    [iv addGestureRecognizer:pan];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:c action:@selector(tap:)];
    [iv addGestureRecognizer:tap];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:c action:@selector(longPress:)];
    lp.minimumPressDuration = 0.6;
    [iv addGestureRecognizer:lp];

    c.win = win; c.pet = iv;
    gCtl = c; gPetWindow = win; gPetView = iv;
    [c bob];
    NSLog(@"NV: pet installed at %.0f,%.0f", cx, cy);
}

static void NVPetFetch(void) {
    NSData *d = [NSData dataWithContentsOfFile:NVPetCachePath()];
    if (d.length > 1000) {
        UIImage *img = [UIImage imageWithData:d];
        if (img) { NVPetShow(img); return; }
    }
    NSURL *u = [NSURL URLWithString:@"https://aka.doubaocdn.com/s/EOCbauJkfz"];
    NSURLSessionDataTask *t = [[NSURLSession sharedSession] dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (data.length < 1000) { NSLog(@"NV: pet fetch failed %@", err); return; }
        UIImage *img = [UIImage imageWithData:data];
        if (!img) { NSLog(@"NV: pet decode failed"); return; }
        [data writeToFile:NVPetCachePath() atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            NVPetShow(img);
        });
    }];
    [t resume];
}

void NVPetInstall(void) {
    if (gCtl) return;
    [[NSFileManager defaultManager] removeItemAtPath:NVPetCachePath() error:nil];
    UIImage *local = [UIImage imageNamed:@"pet512"];
    if (local) { NVPetShow(local); return; }
    NVPetFetch();
}
