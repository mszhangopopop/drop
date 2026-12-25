#import "AxsDropMotionTracker.h"

#import "AxsDropInternal.h"

#import <dispatch/dispatch.h>
#import <math.h>

@implementation AxsDropMotionTracker

+ (instancetype)shared {
    static AxsDropMotionTracker *sharedTracker;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedTracker = [[AxsDropMotionTracker alloc] init];
    });
    return sharedTracker;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _manager = [[CMMotionManager alloc] init];
        _manager.deviceMotionUpdateInterval = 1.0 / 60.0;
    }
    return self;
}

- (void)acquire {
    if (AxsDropGyroCurveEnabled == 1 && self.manager.isDeviceMotionAvailable) {
        self.activeUsers = self.activeUsers + 1;
        self.stopToken = self.stopToken + 1;
        if (!self.manager.isDeviceMotionActive) {
            [self.manager startDeviceMotionUpdates];
        }
    }
}

- (void)releaseMotion {
    if (self.activeUsers > 0) {
        self.activeUsers = self.activeUsers - 1;
    }
    if (self.activeUsers == 0 && self.manager.isDeviceMotionActive) {
        self.stopToken = self.stopToken + 1;
        NSUInteger token = self.stopToken;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(650 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            if (self.stopToken == token && self.activeUsers == 0 && self.manager.isDeviceMotionActive) {
                [self.manager stopDeviceMotionUpdates];
                self.smoothedGravityX = 0;
            }
        });
    }
}

- (double)currentGravityX {
    if (AxsDropGyroCurveEnabled != 1 || !self.manager.isDeviceMotionAvailable) {
        return 0;
    }
    CMDeviceMotion *deviceMotion = self.manager.deviceMotion;
    if (!deviceMotion) {
        return self.smoothedGravityX;
    }
    double gravityX = deviceMotion.gravity.x;
    double clamped = gravityX < -0.65 ? -0.65 : (gravityX > 0.65 ? 0.65 : gravityX);
    if (isnan(gravityX)) {
        clamped = 0;
    }
    self.smoothedGravityX = self.smoothedGravityX + 0.24 * (clamped - self.smoothedGravityX);
    return self.smoothedGravityX;
}

@end
