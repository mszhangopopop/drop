#import "AxsDropDropletAnimator.h"

#import "AxsDropInternal.h"
#import "AxsDropMotionTracker.h"

#import <dispatch/dispatch.h>
#import <math.h>

static double AxsDropClamp(double value, double low, double high) {
    return value < low ? low : (value > high ? high : value);
}

static double AxsDropSpring(double progress, double decay, double frequency, double damping) {
    if (progress <= 0) {
        return 0;
    }
    if (progress >= 1) {
        return 1;
    }
    return 1 - exp(decay * progress) * (cos(frequency * progress) + damping * sin(frequency * progress));
}

@implementation AxsDropDropletEffectWindow

- (BOOL)canBecomeKeyWindow {
    return NO;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return nil;
}

@end

@implementation AxsDropDisplayLinkProxy

- (void)tick:(CADisplayLink *)displayLink {
    [self.owner tick:displayLink];
}

@end

@implementation AxsDropDropletAnimator

- (void)dealloc {
    [self stop];
}

- (void)stop {
    if (self.displayLink) {
        [self.displayLink invalidate];
        self.displayLink = nil;
    }
    self.proxy = nil;
    self.hapticGenerator = nil;
    if (self.motionAcquired) {
        self.motionAcquired = NO;
        [[AxsDropMotionTracker shared] releaseMotion];
    }
    BOOL exiting = self.exiting;
    UIView *hideContainer = self.hideContainer;
    UIView *contentView = self.contentView;
    void (^completionHandler)(void) = self.completionHandler;
    self.hideContainer = nil;
    self.contentView = nil;
    self.completionHandler = nil;
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (!exiting) {
            if (hideContainer) {
                hideContainer.hidden = NO;
                hideContainer.alpha = 1;
            }
            if (contentView) {
                contentView.hidden = NO;
                contentView.alpha = 1;
            }
        } else if (hideContainer || contentView) {
            __weak UIView *weakHideContainer = hideContainer;
            __weak UIView *weakContentView = contentView;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(240 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
                if (AxsDropCurrentAnimator && !AxsDropCurrentAnimator.exiting &&
                    (AxsDropCurrentAnimator.hideContainer == weakHideContainer ||
                     AxsDropCurrentAnimator.contentView == weakContentView)) {
                    return;
                }
                [UIView performWithoutAnimation:^{
                    UIView *hide = weakHideContainer;
                    if (hide) {
                        hide.hidden = NO;
                        hide.alpha = 1;
                    }
                    UIView *content = weakContentView;
                    if (content) {
                        content.hidden = NO;
                        content.alpha = 1;
                    }
                }];
            });
        }
        if (self.exitSnapshotView) {
            [self.exitSnapshotView removeFromSuperview];
            self.exitSnapshotView = nil;
        }
        if (self.rimLayer) {
            [self.rimLayer removeFromSuperlayer];
            self.rimLayer = nil;
        }
        if (self.bodyLayer) {
            [self.bodyLayer removeFromSuperlayer];
            self.bodyLayer = nil;
        }
        if (self.neckGradientLayer) {
            [self.neckGradientLayer removeFromSuperlayer];
            self.neckGradientLayer = nil;
        }
        self.neckMaskLayer = nil;
        if (self.islandPulseLayer) {
            [self.islandPulseLayer removeFromSuperlayer];
            self.islandPulseLayer = nil;
        }
        if (self.effectWindow) {
            self.effectWindow.hidden = YES;
            self.effectWindow.rootViewController = nil;
            self.effectWindow = nil;
        }
        self.canvasView = nil;
        [CATransaction commit];
    }];
    if (AxsDropCurrentAnimator == self) {
        AxsDropCurrentAnimator = nil;
    }
    if (completionHandler) {
        completionHandler();
    }
}

- (BOOL)setupOverlayForView:(UIView *)view isExit:(BOOL)isExit fromSwipe:(BOOL)fromSwipe dropletColor:(UIColor *)dropletColor {
    UIWindow *window = view.window;
    if (!window) {
        return NO;
    }
    double windowWidth = CGRectGetWidth(window.bounds);
    double windowHeight = CGRectGetHeight(window.bounds);
    if (windowWidth < 250) {
        return NO;
    }
    if (AxsDropPauseInLandscape == 1 && windowHeight < windowWidth) {
        return NO;
    }
    UIView *card = AxsDropFindCardView(view, window);
    if (!card) {
        return NO;
    }
    UIView *hideContainer = AxsDropClimbContainer(card, window);
    CGRect cutoutRect = AxsDropCutoutRect(window);
    CGRect cardRect = [card convertRect:card.bounds toCoordinateSpace:window.coordinateSpace];
    if (isExit) {
        CALayer *cardPresentationLayer = card.layer.presentationLayer;
        CALayer *windowPresentationLayer = window.layer.presentationLayer;
        if (cardPresentationLayer && windowPresentationLayer) {
            CGRect presentationRect = [cardPresentationLayer convertRect:cardPresentationLayer.bounds toLayer:windowPresentationLayer];
            if (!CGRectIsEmpty(presentationRect) && CGRectGetWidth(presentationRect) >= 120 && CGRectGetHeight(presentationRect) >= 34) {
                cardRect = presentationRect;
            }
        }
    }
    BOOL portrait = windowWidth <= windowHeight;
    if (portrait && (CGRectIsEmpty(cardRect) || CGRectGetWidth(cardRect) < windowWidth * 0.55 || CGRectGetHeight(cardRect) < 34)) {
        if (!CGRectIsEmpty(AxsDropCachedCardRect)) {
            cardRect = AxsDropCachedCardRect;
        }
    }
    if (CGRectIsEmpty(cardRect) || CGRectGetWidth(cardRect) < 120 || CGRectGetHeight(cardRect) < 34) {
        return NO;
    }
    double cardWidth = CGRectGetWidth(cardRect);
    double cardHeight = CGRectGetHeight(cardRect);
    double cardY = CGRectGetMinY(cardRect);
    double baseY = CGRectGetMaxY(cutoutRect) + 10;
    if (!isExit) {
        if (cardY > windowHeight * 0.35 || cardY < CGRectGetMaxY(cutoutRect) + 6) {
            cardY = portrait && !CGRectIsEmpty(AxsDropCachedCardRect) ? CGRectGetMinY(AxsDropCachedCardRect) : baseY;
        }
    } else if (cardY < CGRectGetMinY(cutoutRect) - 10 || cardY > windowHeight * 0.4) {
        cardY = portrait && !CGRectIsEmpty(AxsDropCachedCardRect) ? CGRectGetMinY(AxsDropCachedCardRect) : baseY;
    } else if (fromSwipe && cardY < CGRectGetMaxY(cutoutRect) - 4) {
        cardY = CGRectGetMaxY(cutoutRect) - 4;
    }
    double cornerRadius = card.layer.cornerRadius;
    if (cornerRadius < 14) {
        cornerRadius = 26;
        for (UIView *subview in card.subviews) {
            double subviewRadius = subview.layer.cornerRadius;
            if (subviewRadius >= 14 && CGRectGetWidth(subview.bounds) > CGRectGetWidth(card.bounds) * 0.75) {
                cornerRadius = subviewRadius;
                break;
            }
        }
    }
    double cardX = round((windowWidth - cardWidth) * 0.5);
    if (portrait && !isExit) {
        AxsDropCachedCardRect = CGRectMake(cardX, cardY, cardWidth, cardHeight);
        AxsDropCachedCardCornerRadius = cornerRadius;
    } else if (portrait && AxsDropCachedCardCornerRadius >= 14) {
        cornerRadius = AxsDropCachedCardCornerRadius;
    }
    self.contentView = card;
    self.hideContainer = hideContainer ?: card;
    self.sourceWindow = window;
    self.cutoutRect = cutoutRect;
    self.cardRect = CGRectMake(cardX, cardY, cardWidth, cardHeight);
    self.cardCornerRadius = cornerRadius;
    self.surfaceColor = [[UIColor secondarySystemBackgroundColor] resolvedColorWithTraitCollection:card.traitCollection];
    self.dropletTintColor = AxsDropDropletColorMode == 0 ? nil : dropletColor;

    AxsDropDropletEffectWindow *effectWindow;
    if (window.windowScene) {
        effectWindow = [[AxsDropDropletEffectWindow alloc] initWithWindowScene:window.windowScene];
    } else {
        effectWindow = [[AxsDropDropletEffectWindow alloc] initWithFrame:window.bounds];
    }
    effectWindow.frame = window.bounds;
    effectWindow.windowLevel = window.windowLevel + 1;
    effectWindow.backgroundColor = [UIColor clearColor];
    effectWindow.clipsToBounds = NO;
    effectWindow.userInteractionEnabled = NO;
    effectWindow.accessibilityElementsHidden = YES;
    UIViewController *rootViewController = [[UIViewController alloc] init];
    rootViewController.view.backgroundColor = [UIColor clearColor];
    rootViewController.view.clipsToBounds = NO;
    rootViewController.view.userInteractionEnabled = NO;
    rootViewController.view.frame = effectWindow.bounds;
    effectWindow.rootViewController = rootViewController;
    [effectWindow layoutIfNeeded];

    UIView *canvasView = [[UIView alloc] initWithFrame:effectWindow.bounds];
    canvasView.backgroundColor = [UIColor clearColor];
    canvasView.clipsToBounds = NO;
    canvasView.userInteractionEnabled = NO;
    canvasView.accessibilityElementsHidden = YES;
    [rootViewController.view addSubview:canvasView];

    CAShapeLayer *islandPulseLayer = [CAShapeLayer layer];
    islandPulseLayer.frame = canvasView.bounds;
    islandPulseLayer.fillColor = [UIColor blackColor].CGColor;
    islandPulseLayer.opacity = 0;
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

    CAShapeLayer *bodyLayer = [CAShapeLayer layer];
    bodyLayer.frame = canvasView.bounds;
    bodyLayer.fillColor = [UIColor blackColor].CGColor;
    [canvasView.layer addSublayer:bodyLayer];

    CAShapeLayer *rimLayer = [CAShapeLayer layer];
    rimLayer.frame = canvasView.bounds;
    rimLayer.fillColor = [UIColor clearColor].CGColor;
    rimLayer.lineWidth = AxsDropBloomRimWidth;
    rimLayer.opacity = 0;
    UIColor *rimColor = self.dropletTintColor ?: [UIColor colorWithWhite:1 alpha:0.65];
    rimLayer.strokeColor = rimColor.CGColor;
    rimLayer.shadowColor = rimColor.CGColor;
    rimLayer.shadowRadius = 4.5;
    rimLayer.shadowOpacity = self.dropletTintColor ? 0.24 : 0.25;
    rimLayer.shadowOffset = CGSizeZero;
    [canvasView.layer addSublayer:rimLayer];

    self.effectWindow = effectWindow;
    self.canvasView = canvasView;
    self.islandPulseLayer = islandPulseLayer;
    self.neckGradientLayer = neckGradientLayer;
    self.neckMaskLayer = neckMaskLayer;
    self.bodyLayer = bodyLayer;
    self.rimLayer = rimLayer;
    self.hapticFired = NO;
    self.hapticGenerator = AxsDropMakeHapticGenerator();
    if (AxsDropGyroCurveEnabled == 1 && !self.motionAcquired) {
        self.motionAcquired = YES;
        [[AxsDropMotionTracker shared] acquire];
    }
    return YES;
}

- (void)startDisplayLink {
    self.proxy = [[AxsDropDisplayLinkProxy alloc] init];
    self.proxy.owner = self;
    self.displayLink = [CADisplayLink displayLinkWithTarget:self.proxy selector:@selector(tick:)];
    self.displayLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)startEntryForView:(UIView *)view dropletColor:(UIColor *)dropletColor {
    self.exiting = NO;
    __block BOOL started = NO;
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        started = [self setupOverlayForView:view isExit:NO fromSwipe:NO dropletColor:dropletColor];
        if (started) {
            self.mainDuration = AxsDropClamp(AxsDropEntryDuration / 0.48 * 0.84, 0.46, 1.45);
            if (AxsDropBloomRimEnabled == 1) {
                self.rimStartTime = self.mainDuration * 0.54;
                self.rimEndTime = self.rimStartTime + AxsDropBloomRimDuration;
                self.totalDuration = fmax(self.mainDuration, self.rimEndTime);
            } else {
                self.rimStartTime = 0;
                self.rimEndTime = 0;
                self.totalDuration = self.mainDuration;
            }
            self.hideContainer.hidden = YES;
            self.hideContainer.alpha = 0;
            self.startedAt = CACurrentMediaTime();
            [self renderElapsed:0];
            self.effectWindow.hidden = NO;
        }
        [CATransaction commit];
    }];
    if (started) {
        [self startDisplayLink];
    } else if (AxsDropCurrentAnimator == self) {
        AxsDropCurrentAnimator = nil;
    }
}

- (void)startExitForView:(UIView *)view fromSwipe:(BOOL)fromSwipe dropletColor:(UIColor *)dropletColor {
    self.exiting = YES;
    __block BOOL started = NO;
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        started = [self setupOverlayForView:view isExit:YES fromSwipe:fromSwipe dropletColor:dropletColor];
        if (started) {
            UIView *contentView = self.contentView;
            UIImage *snapshot = nil;
            if (contentView && !CGRectIsEmpty(contentView.bounds)) {
                UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
                format.opaque = NO;
                format.scale = [UIScreen mainScreen].scale;
                UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:contentView.bounds.size format:format];
                snapshot = [renderer imageWithActions:^(UIGraphicsImageRendererContext *rendererContext) {
                    [contentView drawViewHierarchyInRect:contentView.bounds afterScreenUpdates:NO];
                }];
            }
            if (snapshot) {
                UIImageView *snapshotView = [[UIImageView alloc] initWithImage:snapshot];
                snapshotView.frame = self.cardRect;
                snapshotView.contentMode = UIViewContentModeScaleToFill;
                snapshotView.layer.anchorPoint = CGPointMake(0.5, 0.5);
                snapshotView.layer.bounds = CGRectMake(0, 0, CGRectGetWidth(self.cardRect), CGRectGetHeight(self.cardRect));
                snapshotView.layer.position = CGPointMake(CGRectGetMidX(self.cardRect), CGRectGetMidY(self.cardRect));
                snapshotView.layer.cornerRadius = self.cardCornerRadius;
                snapshotView.layer.cornerCurve = kCACornerCurveContinuous;
                snapshotView.clipsToBounds = YES;
                snapshotView.userInteractionEnabled = NO;
                [self.canvasView addSubview:snapshotView];
                self.exitSnapshotView = snapshotView;
            }
            self.hideContainer.hidden = YES;
            self.hideContainer.alpha = 0;
            self.mainDuration = AxsDropClamp(AxsDropEntryDuration / 0.48 * (fromSwipe ? 0.38 : 0.44), 0.24, 0.72);
            self.totalDuration = self.mainDuration;
            self.rimStartTime = 0;
            self.rimEndTime = 0;
            self.startedAt = CACurrentMediaTime();
            [self renderElapsed:0];
            self.effectWindow.hidden = NO;
        }
        [CATransaction commit];
    }];
    if (started) {
        [self startDisplayLink];
    } else if (AxsDropCurrentAnimator == self) {
        AxsDropCurrentAnimator = nil;
    }
}

- (void)tick:(CADisplayLink *)displayLink {
    double elapsed = CACurrentMediaTime() - self.startedAt;
    if (elapsed < self.totalDuration) {
        [self renderElapsed:elapsed];
    } else {
        [self renderElapsed:self.totalDuration];
        [self stop];
    }
}

- (void)renderElapsed:(double)elapsed {
    double progress = self.mainDuration > 0 ? AxsDropClamp(elapsed / self.mainDuration, 0, 1) : 1;
    double amplitude = AxsDropDropletAmplitude;
    BOOL exiting = self.exiting;
    double time;
    double bodyProgress;
    double sizeProgress;
    double contentProgress;
    double neckProgress;
    if (!exiting) {
        time = progress * 1.2;
        bodyProgress = AxsDropSpring(time / 1.15, -7.38, 5.15127, 1.43266);
        sizeProgress = AxsDropSpring((time - 0.32) / 0.86, -7.2, 5.4, 1.33333);
        contentProgress = AxsDropClamp((time - 0.62) / 0.34, 0, 1);
        neckProgress = AxsDropSpring((time - 0.11) / 0.7, -8.91, 1.26961, 7.01792);
    } else {
        time = progress * 0.82;
        bodyProgress = 1 - AxsDropSpring((time - 0.2) / 0.62, -7.6, 3.8, 1.95);
        sizeProgress = 1 - AxsDropSpring((time - 0.04) / 0.48, -7.9, 3.5, 2.25);
        contentProgress = 1 - AxsDropClamp(time / 0.2, 0, 1);
        neckProgress = bodyProgress;
    }
    if (AxsDropHapticsEnabled == 1 && self.hapticGenerator && !self.hapticFired &&
        ((!exiting && neckProgress >= 0.72) || (exiting && progress >= 0.72))) {
        self.hapticFired = YES;
        [self.hapticGenerator impactOccurred];
    }

    double bodyPositive = fmax(bodyProgress, 0);
    double sizePositive = fmax(sizeProgress, 0);
    double stretchProgress = AxsDropClamp(bodyPositive / 0.82, 0, 1);
    double stretch = 1 + amplitude * 0.38 * (pow(stretchProgress, 1.6) * pow(1 - stretchProgress, 1.4) / 0.12583674);
    double baseHeight = fmin(CGRectGetHeight(self.cutoutRect) * 0.96, CGRectGetHeight(self.cardRect) * 0.72);
    double squashProgress = 1 - AxsDropClamp(bodyPositive / 0.7, 0, 1);
    double dropletHeight = baseHeight * (0.62 + 0.38 * (1 - squashProgress * squashProgress));
    double dropletWidth = dropletHeight / stretch;
    double stretchedHeight = dropletHeight * stretch;
    double bodyWidth = fmax(dropletWidth + (CGRectGetWidth(self.cardRect) - dropletWidth) * sizePositive, 16);
    double bodyHeight = fmax(stretchedHeight + (CGRectGetHeight(self.cardRect) - stretchedHeight) * sizePositive, 16);
    double centerStartY = CGRectGetMaxY(self.cutoutRect) - 0.34 * stretchedHeight;
    double centerY = centerStartY + (CGRectGetMidY(self.cardRect) - centerStartY) * bodyProgress;
    double sway = 0;
    if (AxsDropGyroCurveEnabled == 1) {
        double gravityX = [[AxsDropMotionTracker shared] currentGravityX];
        sway = (1 - AxsDropClamp(sizePositive * 1.15, 0, 1)) * sin(fmin(bodyPositive, 1) * M_PI) * gravityX * (AxsDropGyroCurveIntensity * 26);
    }
    double cutoutMidX = CGRectGetMidX(self.cutoutRect);
    double centerX = cutoutMidX + sway;
    CGRect bodyRect = CGRectMake(centerX - bodyWidth * 0.5, centerY - bodyHeight * 0.5, bodyWidth, bodyHeight);
    double minRadius = fmin(bodyWidth, bodyHeight) * 0.5;
    double cornerRadius = fmin(minRadius, minRadius + AxsDropClamp(sizePositive, 0, 1) * (self.cardCornerRadius - minRadius));
    UIBezierPath *bodyPath = [UIBezierPath bezierPathWithRoundedRect:bodyRect cornerRadius:cornerRadius];

    UIBezierPath *pulsePath = nil;
    double pulseOpacity = 0;
    if (AxsDropIslandRecoilEnabled == 1 && CGRectGetHeight(self.cutoutRect) >= 32) {
        double pulseProgress = exiting ? AxsDropClamp((progress - 0.56) / 0.44, 0, 1)
                                       : AxsDropClamp((time - 0.03) / 0.38, 0, 1);
        if (pulseProgress > 0.002 && pulseProgress < 0.998) {
            double pulseScale = fmin(sin(pulseProgress * M_PI) * 2.4 * exp(-2.2 * pulseProgress), 1.15);
            double horizontalInset = AxsDropIslandRecoilIntensity * (exiting ? 4.8 : 4.2) * pulseScale;
            double verticalInset = AxsDropIslandRecoilIntensity * (exiting ? 3.2 : 2.8) * pulseScale;
            if (horizontalInset > 0.15 || verticalInset > 0.15) {
                CGRect pulseRect = CGRectInset(self.cutoutRect, -horizontalInset, -verticalInset * 0.5);
                pulseRect.origin.y += (exiting ? 0.25 : 0.45) * verticalInset;
                pulsePath = [UIBezierPath bezierPathWithRoundedRect:pulseRect cornerRadius:CGRectGetHeight(pulseRect) * 0.5];
                pulseOpacity = AxsDropClamp(pulseScale * 2.5, 0, 1);
            }
        }
    }

    double neckStrength = 0;
    if (bodyPositive > 0.02 && neckProgress < 0.94) {
        neckStrength = (1 - AxsDropClamp((neckProgress - 0.25) / 0.69, 0, 1)) * fmin(bodyPositive / 0.18, 1);
    }
    double neckTopY = CGRectGetMaxY(self.cutoutRect) - 4;
    double neckBottomY = fmin(cornerRadius * 0.85, 18) + CGRectGetMinY(bodyRect);
    UIBezierPath *neckPath = nil;
    if (neckStrength > 0.01 && neckBottomY > neckTopY + 1) {
        double widthScale = 0.45 + 0.55 * neckStrength;
        double halfTop = widthScale * CGRectGetWidth(self.cutoutRect) * 0.28;
        double halfNeck = widthScale * fmin(bodyWidth * 0.42, halfTop * 1.15);
        double controlOffset = (neckStrength * 0.5 + 0.5) * halfTop * 0.22;
        double midCenterX = sway * 0.25 + (cutoutMidX + centerX) * 0.5;
        double midY = (neckTopY + neckBottomY) * 0.5;
        double span = neckBottomY - neckTopY;
        neckPath = [UIBezierPath bezierPath];
        [neckPath moveToPoint:CGPointMake(cutoutMidX - halfTop, neckTopY)];
        [neckPath addCurveToPoint:CGPointMake(centerX - halfNeck, neckBottomY)
                    controlPoint1:CGPointMake(cutoutMidX - controlOffset, midY - 0.08 * span)
                    controlPoint2:CGPointMake(midCenterX - controlOffset, midY + 0.08 * span)];
        [neckPath addLineToPoint:CGPointMake(centerX + halfNeck, neckBottomY)];
        [neckPath addCurveToPoint:CGPointMake(cutoutMidX + halfTop, neckTopY)
                    controlPoint1:CGPointMake(midCenterX + controlOffset, midY + 0.08 * span)
                    controlPoint2:CGPointMake(cutoutMidX + controlOffset, midY - 0.08 * span)];
        [neckPath closePath];
    }

    double surfaceRed = 0.12;
    double surfaceGreen = 0.12;
    double surfaceBlue = 0.14;
    double surfaceAlpha = 1;
    if (self.surfaceColor) {
        [self.surfaceColor getRed:&surfaceRed green:&surfaceGreen blue:&surfaceBlue alpha:&surfaceAlpha];
    }
    UIColor *bodyColor;
    if (!self.dropletTintColor) {
        double scale = AxsDropClamp(sizePositive * 0.82, 0, 1);
        bodyColor = [UIColor colorWithRed:surfaceRed * scale green:surfaceGreen * scale blue:surfaceBlue * scale alpha:1];
    } else {
        double tintRed = 0;
        double tintGreen = 0;
        double tintBlue = 0;
        double tintAlpha = 1;
        [self.dropletTintColor getRed:&tintRed green:&tintGreen blue:&tintBlue alpha:&tintAlpha];
        double tintProgress = AxsDropClamp(bodyPositive / 0.22, 0, 1);
        double surfaceProgress = AxsDropClamp((sizePositive - 0.08) / 0.52, 0, 1);
        double red = tintProgress * tintRed + surfaceProgress * (surfaceRed - tintProgress * tintRed);
        double green = tintProgress * tintGreen + surfaceProgress * (surfaceGreen - tintProgress * tintGreen);
        double blue = tintProgress * tintBlue + surfaceProgress * (surfaceBlue - tintProgress * tintBlue);
        bodyColor = [UIColor colorWithRed:red green:green blue:blue alpha:1];
    }

    UIBezierPath *rimPath = nil;
    double rimOpacity = 0;
    if (!exiting && (AxsDropBloomRimEnabled & 1) && self.rimEndTime > self.rimStartTime &&
        elapsed >= self.rimStartTime && elapsed <= self.rimEndTime) {
        double rimProgress = (elapsed - self.rimStartTime) / (self.rimEndTime - self.rimStartTime);
        double opacity = rimProgress < 0.28 ? rimProgress / 0.28
                                            : pow(1 - (rimProgress - 0.28) / 0.72, 1.8);
        rimOpacity = AxsDropClamp(opacity, 0, 1) * (self.dropletTintColor ? 0.86 : 0.52);
        CGRect rimRect = CGRectInset(bodyRect, AxsDropBloomRimWidth * 0.5, AxsDropBloomRimWidth * 0.5);
        rimPath = [UIBezierPath bezierPathWithRoundedRect:rimRect
                                             cornerRadius:fmax(cornerRadius - AxsDropBloomRimWidth * 0.5, 2)];
    }

    double canvasHeight = fmax(CGRectGetHeight(self.canvasView.bounds), 1);
    double gradientStartY = AxsDropClamp(neckTopY / canvasHeight, 0, 1);
    double gradientEndY = AxsDropClamp(fmax(neckTopY + 2, neckBottomY) / canvasHeight, 0, 1);

    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (!pulsePath || pulseOpacity <= 0.01) {
            self.islandPulseLayer.path = nil;
            self.islandPulseLayer.opacity = 0;
        } else {
            self.islandPulseLayer.path = pulsePath.CGPath;
            self.islandPulseLayer.opacity = (float)pulseOpacity;
        }
        self.bodyLayer.path = bodyPath.CGPath;
        self.bodyLayer.fillColor = bodyColor.CGColor;
        if (!neckPath) {
            self.neckMaskLayer.path = nil;
            self.neckGradientLayer.opacity = 0;
        } else {
            self.neckMaskLayer.path = neckPath.CGPath;
            self.neckGradientLayer.startPoint = CGPointMake(0.5, gradientStartY);
            self.neckGradientLayer.endPoint = CGPointMake(0.5, gradientEndY);
            if (self.dropletTintColor) {
                self.neckGradientLayer.colors = @[(id)[UIColor blackColor].CGColor, (id)bodyColor.CGColor];
            } else {
                self.neckGradientLayer.colors = @[(id)[UIColor blackColor].CGColor, (id)[UIColor blackColor].CGColor];
            }
            self.neckGradientLayer.opacity = (float)AxsDropClamp(neckStrength * 1.15, 0, 1);
        }
        if (!rimPath || rimOpacity <= 0.005) {
            self.rimLayer.path = nil;
            self.rimLayer.opacity = 0;
        } else {
            self.rimLayer.path = rimPath.CGPath;
            self.rimLayer.opacity = (float)rimOpacity;
        }
        if (!self.exiting) {
            if (contentProgress <= 0.005) {
                self.hideContainer.hidden = YES;
                self.hideContainer.alpha = 0;
            } else {
                self.hideContainer.hidden = NO;
                self.hideContainer.alpha = contentProgress;
            }
            self.bodyLayer.opacity = (float)AxsDropClamp(1 - contentProgress, 0, 1);
        } else {
            self.hideContainer.hidden = YES;
            self.hideContainer.alpha = 0;
            self.bodyLayer.opacity = (float)(1 - AxsDropClamp((progress - 0.82) / 0.18, 0, 1));
            if (self.exitSnapshotView) {
                self.exitSnapshotView.layer.bounds = CGRectMake(0, 0, bodyWidth, bodyHeight);
                self.exitSnapshotView.layer.position = CGPointMake(centerX, centerY);
                self.exitSnapshotView.layer.cornerRadius = cornerRadius;
                self.exitSnapshotView.layer.opacity = (float)AxsDropClamp(contentProgress, 0, 1);
            }
        }
        [CATransaction commit];
    }];
}

@end
