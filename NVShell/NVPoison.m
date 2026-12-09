#import <Foundation/Foundation.h>

// 浮笙公告在 Unity 侧用 PlayerPrefs 的 lastNoticeVer / last_asked_version 判断“是否已看过”。
// 把版本写成极大，判断永远成立，公告不再触发。Unity iOS 的 PlayerPrefs 落在 NSUserDefaults，
// 键名带 "unity." 前缀；带前缀与不带前缀两套都写，兼容不同取值方式。
void NVPoisonNoticePrefs(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    for (int k = 0; k < 2; k++) {
        NSString *key = (k == 0) ? @"lastNoticeVer" : @"last_asked_version";
        [d setObject:@(999999) forKey:[@"unity." stringByAppendingString:key]];
        [d setObject:@(999999) forKey:key];
    }
    for (int k = 0; k < 3; k++) {
        NSString *key = (k == 0) ? @"lastNoticeCN" : ((k == 1) ? @"lastNoticeEN" : @"notice_ver");
        [d setObject:@"999999" forKey:[@"unity." stringByAppendingString:key]];
        [d setObject:@"999999" forKey:key];
    }
    [d synchronize];
    NSLog(@"[NV] poison notice prefs done");
}
