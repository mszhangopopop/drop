#import "AxsDropMagneticNeckController.h"
#import "AxsDropInternal.h"

#import <objc/runtime.h>
#import <math.h>

@implementation AxsDropMagneticLinkProxy

- (void)tickCollapse:(CADisplayLink *)link {
    [self.owner db_tickCollapse:link];
}

@end

@implementation AxsDropMagneticNeckController

+ (instancetype)shared {
    static AxsDropMagneticNeckController *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (void)attachToBannerView:(UIView *)view dropletColor:(UIColor *)color {
    if (!view || !view.window) {
        return;
    }
    UIView *card = AxsDropFindCardView(view, view.window);
    if (!card) {
        return;
    }
    if (color) {
        objc_setAssociatedObject(card, AxsDropColorAssociationKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIPanGestureRecognizer *gesture = objc_getAssociatedObject(card, AxsDropPanAssociationKey);
    if (!gesture || gesture.view != card) {
        gesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(db_handleBannerPan:)];
        gesture.cancelsTouchesInView = NO;
        gesture.delaysTouchesBegan = NO;
        gesture.delaysTouchesEnded = NO;
        gesture.delegate = self;
        [card addGestureRecognizer:gesture];
        objc_setAssociatedObject(card, AxsDropPanAssociationKey, gesture, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

- (BOOL)db_ensureOverlayForWindow:(UIWindow *)window tintColor:(UIColor *)tintColor {
    if (!window || CGRectGetWidth(window.bounds) < 250.0) {
        return NO;
    }
    if (AxsDropPauseInLandscape == 1 && CGRectGetWidth(window.bounds) > CGRectGetHeight(window.bounds)) {
        return NO;
    }
    if (!self.overlayWindow || self.sourceWindow != window) {
        [self cancelImmediate];
        self.sourceWindow = window;
        self.cutoutRect = AxsDropCutoutRect(window);
        self.tintColor = AxsDropDropletColorMode == 0 ? nil : tintColor;
        [UIView performWithoutAnimation:^{
            [CATransaction begin];
            [CATransaction setDisableActions:YES];
            AxsDropDropletEffectWindow *overlayWindow;
            if (window.windowScene) {
                overlayWindow = [[AxsDropDropletEffectWindow alloc] initWithWindowScene:window.windowScene];
            } else {
                overlayWindow = [[AxsDropDropletEffectWindow alloc] initWithFrame:window.bounds];
            }
            overlayWindow.frame = window.bounds;
            overlayWindow.windowLevel = window.windowLevel + 1.0;
            overlayWindow.backgroundColor = [UIColor clearColor];
            overlayWindow.clipsToBounds = NO;
            overlayWindow.userInteractionEnabled = NO;
            overlayWindow.accessibilityElementsHidden = YES;
            UIViewController *rootViewController = [[UIViewController alloc] init];
            rootViewController.view.backgroundColor = [UIColor clearColor];
            rootViewController.view.clipsToBounds = NO;
            rootViewController.view.userInteractionEnabled = NO;
            rootViewController.view.frame = overlayWindow.bounds;
            overlayWindow.rootViewController = rootViewController;
            [overlayWindow layoutIfNeeded];
            UIView *canvasView = [[UIView alloc] initWithFrame:overlayWindow.bounds];
            canvasView.backgroundColor = [UIColor clearColor];
            canvasView.clipsToBounds = NO;
            canvasView.userInteractionEnabled = NO;
            canvasView.accessibilityElementsHidden = YES;
            [rootViewController.view addSubview:canvasView];
            CAShapeLayer *islandPulseLayer = [CAShapeLayer layer];
            islandPulseLayer.frame = canvasView.bounds;
            islandPulseLayer.fillColor = [UIColor blackColor].CGColor;
            islandPulseLayer.opacity = 0.0;
            [canvasView.layer addSublayer:islandPulseLayer];
            CAGradientLayer *neckGradientLayer = [CAGradientLayer layer];
            neckGradientLayer.frame = canvasView.bounds;
            neckGradientLayer.colors = @[(id)[UIColor blackColor].CGColor, (id)[UIColor blackColor].CGColor];
            neckGradientLayer.locations = @[@0.0, @1.0];
            CAShapeLayer *neckMaskLayer = [CAShapeLayer layer];
            neckMaskLayer.frame = canvasView.bounds;
            neckMaskLayer.fillColor = [UIColor whiteColor].CGColor;
            neckGradientLayer.mask = neckMaskLayer;
            [canvasView.layer addSublayer:neckGradientLayer];
            overlayWindow.hidden = NO;
            self.overlayWindow = overlayWindow;
            self.canvasView = canvasView;
            self.islandPulseLayer = islandPulseLayer;
            self.neckGradientLayer = neckGradientLayer;
            self.neckMaskLayer = neckMaskLayer;
            [CATransaction commit];
        }];
        self.latchHapticFired = NO;
        self.hapticGenerator = AxsDropMakeHapticGenerator();
        if (AxsDropGyroCurveEnabled == 1 && !self.motionAcquired) {
            self.motionAcquired = YES;
            [[AxsDropMotionTracker shared] acquire];
        }
        self.active = YES;
    } else {
        self.tintColor = AxsDropDropletColorMode == 0 ? nil : tintColor;
    }
    return YES;
}

- (void)db_renderNeckProgress:(double)progress attachY:(double)attachY cardMidX:(double)cardMidX cardWidth:(double)cardWidth {
    if (!self.overlayWindow || !self.canvasView) {
        return;
    }
    CGRect cutoutRect = self.cutoutRect;
    double cutoutMidX = CGRectGetMidX(cutoutRect);
    progress = fmin(progress, 1.0);
    if (progress < 0.0) {
        progress = 0.0;
    }
    double sway = 0.0;
    if (AxsDropGyroCurveEnabled == 1) {
        sway = progress * [[AxsDropMotionTracker shared] currentGravityX] * 16.0 * AxsDropGyroCurveIntensity;
    }
    double topY = CGRectGetMaxY(cutoutRect) - 4.0;
    double bottomY = fmax(topY + 2.0, fmin(attachY, topY + 95.0));
    UIBezierPath *neckPath = nil;
    if (progress > 0.015 && bottomY - topY > 2.0) {
        double strength = AxsDropMagneticNeckStrength;
        if (strength <= 0.5) {
            strength = 0.5;
        }
        strength = fmin(strength, 2.0);
        double halfTop = (0.85 + 0.15 * strength) * (0.2 + 0.2 * progress) * CGRectGetWidth(cutoutRect);
        double halfBottom = fmin(cardWidth * 0.34, (1.28 + 0.35 * progress) * halfTop);
        double control = (0.16 + 0.34 * progress) * halfTop;
        if (control <= 3.5) {
            control = 3.5;
        }
        double span = bottomY - topY;
        double midY = topY + span * 0.5;
        double bottomCenterX = cutoutMidX + 0.35 * (cardMidX - cutoutMidX) + 0.45 * sway;
        double midCenterX = 0.45 * sway + (cutoutMidX + bottomCenterX) * 0.5;
        neckPath = [UIBezierPath bezierPath];
        [neckPath moveToPoint:CGPointMake(cutoutMidX - halfTop, topY)];
        [neckPath addCurveToPoint:CGPointMake(bottomCenterX - halfBottom, bottomY)
                    controlPoint1:CGPointMake(cutoutMidX - control, midY - 0.08 * span)
                    controlPoint2:CGPointMake(midCenterX - control, midY + 0.08 * span)];
        [neckPath addLineToPoint:CGPointMake(bottomCenterX + halfBottom, bottomY)];
        [neckPath addCurveToPoint:CGPointMake(cutoutMidX + halfTop, topY)
                    controlPoint1:CGPointMake(midCenterX + control, midY + 0.08 * span)
                    controlPoint2:CGPointMake(cutoutMidX + control, midY - 0.08 * span)];
        [neckPath closePath];
    }
    UIBezierPath *pulsePath = nil;
    double pulseOpacity = 0.0;
    if (AxsDropIslandRecoilEnabled == 1 && progress > 0.05 && CGRectGetHeight(cutoutRect) >= 32.0) {
        double insetY = progress * AxsDropIslandRecoilIntensity * 2.4;
        CGRect pulseRect = CGRectInset(cutoutRect, AxsDropIslandRecoilIntensity * -3.6 * progress, insetY * -0.5);
        pulseRect.origin.y += 0.45 * insetY;
        pulsePath = [UIBezierPath bezierPathWithRoundedRect:pulseRect cornerRadius:CGRectGetHeight(pulseRect) * 0.5];
        pulseOpacity = fmin(progress * 1.4, 1.0);
    }
    double canvasHeight = fmax(CGRectGetHeight(self.canvasView.bounds), 1.0);
    double gradientStartY = fmin(fmax(topY / canvasHeight, 0.0), 1.0);
    double gradientEndY = fmin(fmax(bottomY / canvasHeight, 0.0), 1.0);
    UIColor *tintColor = self.tintColor ?: [UIColor blackColor];
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (!pulsePath || pulseOpacity <= 0.01) {
            self.islandPulseLayer.path = NULL;
            self.islandPulseLayer.opacity = 0.0;
        } else {
            self.islandPulseLayer.path = pulsePath.CGPath;
            self.islandPulseLayer.opacity = (float)pulseOpacity;
        }
        if (!neckPath) {
            self.neckMaskLayer.path = NULL;
            self.neckGradientLayer.opacity = 0.0;
        } else {
            self.neckMaskLayer.path = neckPath.CGPath;
            self.neckGradientLayer.startPoint = CGPointMake(0.5, gradientStartY);
            self.neckGradientLayer.endPoint = CGPointMake(0.5, gradientEndY);
            self.neckGradientLayer.colors = @[(id)[UIColor blackColor].CGColor, (id)tintColor.CGColor];
            double opacity = progress * 1.15;
            opacity = fmin(opacity, 1.0);
            if (opacity < 0.0) {
                opacity = 0.0;
            }
            self.neckGradientLayer.opacity = (float)opacity;
        }
        [CATransaction commit];
    }];
}

- (void)updateInteractiveCard:(UIView *)card window:(UIWindow *)window upwardPull:(double)upwardPull cardTopY:(double)cardTopY cardMidX:(double)cardMidX cardWidth:(double)cardWidth tintColor:(UIColor *)tintColor {
    if (AxsDropMagneticSwipeNeckEnabled == 1 && !AxsDropShouldPause()) {
        if (self.collapseLink) {
            [self.collapseLink invalidate];
            self.collapseLink = nil;
            self.collapseProxy = nil;
        }
        if (upwardPull <= 2.0) {
            if (self.active) {
                [self db_renderNeckProgress:0.0 attachY:cardTopY + 10.0 cardMidX:cardMidX cardWidth:cardWidth];
            }
        } else if ([self db_ensureOverlayForWindow:window tintColor:tintColor]) {
            double strength = AxsDropMagneticNeckStrength;
            if (strength <= 0.5) {
                strength = 0.5;
            }
            double progress = upwardPull / (52.0 / strength);
            progress = fmin(progress, 1.0);
            if (progress < 0.0) {
                progress = 0.0;
            }
            if (AxsDropHapticsEnabled == 1 && self.hapticGenerator && progress >= 0.48 && !self.latchHapticFired) {
                self.latchHapticFired = YES;
                [self.hapticGenerator impactOccurred];
            }
            self.trackedCard = card;
            self.lastPullProgress = progress;
            self.lastAttachY = cardTopY + 12.0;
            self.lastCardMidX = cardMidX;
            self.lastCardWidth = cardWidth;
            [self db_renderNeckProgress:progress attachY:self.lastAttachY cardMidX:cardMidX cardWidth:cardWidth];
        }
    } else {
        [self cancelImmediate];
    }
}

- (void)db_handleBannerPan:(UIPanGestureRecognizer *)gesture {
    if (AxsDropMagneticSwipeNeckEnabled != 1 || AxsDropShouldPause()) {
        if (self.active) {
            [self cancelImmediate];
        }
        return;
    }
    if (AxsDropCurrentAnimator) {
        return;
    }
    UIView *card = gesture.view;
    UIWindow *window = card.window;
    if (!card || !window) {
        if (self.active) {
            [self cancelImmediate];
        }
        return;
    }
    if (gesture.state == UIGestureRecognizerStateBegan) {
        self.startCardRect = [card convertRect:card.bounds toCoordinateSpace:window.coordinateSpace];
        return;
    }
    if (gesture.state != UIGestureRecognizerStateChanged) {
        if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled || gesture.state == UIGestureRecognizerStateFailed) {
            if (self.active) {
                [self beginCollapse];
            }
        }
        return;
    }
    CGPoint translation = [gesture translationInView:window];
    CGRect cardRect = [card convertRect:card.bounds toCoordinateSpace:window.coordinateSpace];
    CALayer *cardPresentationLayer = card.layer.presentationLayer;
    CALayer *windowPresentationLayer = window.layer.presentationLayer;
    if (cardPresentationLayer && windowPresentationLayer) {
        CGRect presentationRect = [cardPresentationLayer convertRect:cardPresentationLayer.bounds toLayer:windowPresentationLayer];
        if (!CGRectIsEmpty(presentationRect) && CGRectGetWidth(presentationRect) >= 120.0) {
            cardRect = presentationRect;
        }
    }
    double cardTopY = CGRectGetMinY(cardRect);
    if (!CGRectIsEmpty(self.startCardRect) && fabs(cardTopY - CGRectGetMinY(self.startCardRect)) < 1.0 && translation.y < -2.0) {
        cardTopY = CGRectGetMinY(self.startCardRect) + 0.55 * translation.y;
    }
    UIColor *color = nil;
    if (AxsDropDropletColorMode == 1) {
        color = objc_getAssociatedObject(card, AxsDropColorAssociationKey);
    } else if (AxsDropDropletColorMode == 2) {
        color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
    }
    [self updateInteractiveCard:card
                         window:window
                     upwardPull:-translation.y
                       cardTopY:cardTopY
                       cardMidX:CGRectGetMidX(cardRect)
                      cardWidth:CGRectGetWidth(cardRect)
                      tintColor:color];
}

- (void)beginCollapse {
    if (!self.active || !self.overlayWindow) {
        [self cancelImmediate];
        return;
    }
    if (self.collapseLink) {
        [self.collapseLink invalidate];
        self.collapseLink = nil;
    }
    self.collapseStartProgress = self.lastPullProgress;
    self.collapseStartedAt = CACurrentMediaTime();
    self.collapseProxy = [[AxsDropMagneticLinkProxy alloc] init];
    self.collapseProxy.owner = self;
    self.collapseLink = [CADisplayLink displayLinkWithTarget:self.collapseProxy selector:@selector(tickCollapse:)];
    self.collapseLink.preferredFrameRateRange = CAFrameRateRangeMake(60.0, 120.0, 120.0);
    [self.collapseLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)db_tickCollapse:(CADisplayLink *)link {
    double progress = (CACurrentMediaTime() - self.collapseStartedAt) / 0.18;
    progress = fmin(progress, 1.0);
    if (progress < 0.0) {
        progress = 0.0;
    }
    if (progress < 1.0) {
        [self db_renderNeckProgress:(1.0 - progress) * (1.0 - progress) * self.collapseStartProgress
                            attachY:self.lastAttachY
                           cardMidX:self.lastCardMidX
                          cardWidth:self.lastCardWidth];
    } else {
        [self cancelImmediate];
    }
}

- (void)cancelImmediate {
    if (self.collapseLink) {
        [self.collapseLink invalidate];
        self.collapseLink = nil;
    }
    self.collapseProxy = nil;
    self.hapticGenerator = nil;
    self.active = NO;
    self.latchHapticFired = NO;
    self.lastPullProgress = 0.0;
    if (self.motionAcquired) {
        self.motionAcquired = NO;
        [[AxsDropMotionTracker shared] releaseMotion];
    }
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (self.neckGradientLayer) {
            [self.neckGradientLayer removeFromSuperlayer];
            self.neckGradientLayer = nil;
        }
        self.neckMaskLayer = nil;
        if (self.islandPulseLayer) {
            [self.islandPulseLayer removeFromSuperlayer];
            self.islandPulseLayer = nil;
        }
        if (self.overlayWindow) {
            self.overlayWindow.hidden = YES;
            self.overlayWindow.rootViewController = nil;
            self.overlayWindow = nil;
        }
        self.canvasView = nil;
        [CATransaction commit];
    }];
    self.trackedCard = nil;
    self.sourceWindow = nil;
}

@end
