#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>

@interface AxsDropDropletEffectWindow : UIWindow

@end

@class AxsDropDropletAnimator;

@interface AxsDropDisplayLinkProxy : NSObject

@property (nonatomic, weak) AxsDropDropletAnimator *owner;

- (void)tick:(CADisplayLink *)displayLink;

@end

@interface AxsDropDropletAnimator : NSObject

@property (nonatomic, weak) UIView *contentView;
@property (nonatomic, weak) UIView *hideContainer;
@property (nonatomic, weak) UIWindow *sourceWindow;
@property (nonatomic, strong) AxsDropDropletEffectWindow *effectWindow;
@property (nonatomic, strong) UIView *canvasView;
@property (nonatomic, strong) CAShapeLayer *islandPulseLayer;
@property (nonatomic, strong) CAGradientLayer *neckGradientLayer;
@property (nonatomic, strong) CAShapeLayer *neckMaskLayer;
@property (nonatomic, strong) CAShapeLayer *bodyLayer;
@property (nonatomic, strong) CAShapeLayer *rimLayer;
@property (nonatomic, strong) UIImageView *exitSnapshotView;
@property (nonatomic, strong) UIColor *surfaceColor;
@property (nonatomic, strong) UIColor *dropletTintColor;
@property (nonatomic, strong) UIImpactFeedbackGenerator *hapticGenerator;
@property (nonatomic) BOOL hapticFired;
@property (nonatomic) BOOL motionAcquired;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) AxsDropDisplayLinkProxy *proxy;
@property (nonatomic) double startedAt;
@property (nonatomic) double mainDuration;
@property (nonatomic) double totalDuration;
@property (nonatomic) double rimStartTime;
@property (nonatomic) double rimEndTime;
@property (nonatomic) BOOL exiting;
@property (nonatomic) CGRect cutoutRect;
@property (nonatomic) CGRect cardRect;
@property (nonatomic) double cardCornerRadius;
@property (nonatomic, copy) void (^completionHandler)(void);

- (void)stop;
- (BOOL)setupOverlayForView:(UIView *)view isExit:(BOOL)isExit fromSwipe:(BOOL)fromSwipe dropletColor:(UIColor *)dropletColor;
- (void)startDisplayLink;
- (void)startEntryForView:(UIView *)view dropletColor:(UIColor *)dropletColor;
- (void)startExitForView:(UIView *)view fromSwipe:(BOOL)fromSwipe dropletColor:(UIColor *)dropletColor;
- (void)tick:(CADisplayLink *)displayLink;
- (void)renderElapsed:(double)elapsed;

@end
