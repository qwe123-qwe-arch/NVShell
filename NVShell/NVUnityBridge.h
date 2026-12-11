#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

BOOL NVUnityLoad(void);
void NVUnityBoot(NSDictionary * _Nullable launchOptions);
void NVUnityShow(void);
int  NVUnityMain(int argc, char *argv[]);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
