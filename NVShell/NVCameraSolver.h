#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NVReconstructResult : NSObject
@property (nonatomic, strong) NSArray<NSNumber *> *cameraPath;
@property (nonatomic, strong) NSArray<NSNumber *> *points;
@property (nonatomic) NSInteger framesUsed;
@property (nonatomic) double inlierRatio;
@property (nonatomic, strong) NSString *message;
@end

@interface NVCameraSolver : NSObject
+ (nullable NVReconstructResult *)reconstructVideo:(NSString *)path
                                        maxFrames:(NSInteger)maxFrames
                                         progress:(void (^_Nullable)(double value))progress;
@end

NS_ASSUME_NONNULL_END
