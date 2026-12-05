#import <Foundation/Foundation.h>

@interface NVReconstructResult : NSObject
@property (nonatomic, strong) NSArray<NSNumber *> *cameraPath;
@property (nonatomic, strong) NSArray<NSNumber *> *points;
@property (nonatomic) NSInteger framesUsed;
@property (nonatomic) double inlierRatio;
@property (nonatomic, strong) NSString *message;
@end

@interface NVCameraSolver : NSObject
+ (NVReconstructResult *)reconstructVideo:(NSString *)path
                                maxFrames:(NSInteger)maxFrames
                                 progress:(void (^)(double value))progress;
@end
