#import <UIKit/UIKit.h>

@class AxsDropDropletEffectWindow;
@class AxsDropMagneticNeckController;

@interface AxsDropMagneticLinkProxy : NSObject

@property (weak, nonatomic) AxsDropMagneticNeckController *owner;

- (void)tickCollapse:(CADisplayLink *)link;

@end

@interface AxsDropMagneticNeckController : NSObject <UIGestureRecognizerDelegate>

@property (weak, nonatomic) UIView *trackedCard;
@property (weak, nonatomic) UIWindow *sourceWindow;
@property (strong, nonatomic) AxsDropDropletEffectWindow *overlayWindow;
@property (strong, nonatomic) UIView *canvasView;
@property (strong, nonatomic) CAShapeLayer *islandPulseLayer;
@property (strong, nonatomic) CAGradientLayer *neckGradientLayer;
@property (strong, nonatomic) CAShapeLayer *neckMaskLayer;
@property (strong, nonatomic) UIColor *tintColor;
@property (nonatomic) CGRect cutoutRect;
@property (nonatomic) CGRect startCardRect;
@property (nonatomic) double lastPullProgress;
@property (nonatomic) double lastAttachY;
@property (nonatomic) double lastCardMidX;
@property (nonatomic) double lastCardWidth;
@property (nonatomic) BOOL active;
@property (nonatomic) BOOL latchHapticFired;
@property (nonatomic) BOOL motionAcquired;
@property (strong, nonatomic) UIImpactFeedbackGenerator *hapticGenerator;
@property (strong, nonatomic) CADisplayLink *collapseLink;
@property (strong, nonatomic) AxsDropMagneticLinkProxy *collapseProxy;
@property (nonatomic) double collapseStartedAt;
@property (nonatomic) double collapseStartProgress;

+ (instancetype)shared;
- (void)attachToBannerView:(UIView *)view dropletColor:(UIColor *)color;
- (BOOL)db_ensureOverlayForWindow:(UIWindow *)window tintColor:(UIColor *)tintColor;
- (void)db_renderNeckProgress:(double)progress attachY:(double)attachY cardMidX:(double)cardMidX cardWidth:(double)cardWidth;
- (void)updateInteractiveCard:(UIView *)card window:(UIWindow *)window upwardPull:(double)upwardPull cardTopY:(double)cardTopY cardMidX:(double)cardMidX cardWidth:(double)cardWidth tintColor:(UIColor *)tintColor;
- (void)db_handleBannerPan:(UIPanGestureRecognizer *)gesture;
- (void)beginCollapse;
- (void)db_tickCollapse:(CADisplayLink *)link;
- (void)cancelImmediate;

@end
