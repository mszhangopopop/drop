#import <CoreMotion/CoreMotion.h>
#import <Foundation/Foundation.h>

@interface AxsDropMotionTracker : NSObject

@property (nonatomic, strong) CMMotionManager *manager;
@property (nonatomic) NSInteger activeUsers;
@property (nonatomic) NSUInteger stopToken;
@property (nonatomic) double smoothedGravityX;

+ (instancetype)shared;
- (void)acquire;
- (void)releaseMotion;
- (double)currentGravityX;

@end
