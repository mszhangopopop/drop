#import "AxsDropPreviewManager.h"
#import "AxsDropInternal.h"

#import <math.h>

@implementation AxsDropPreviewBannerWindow

- (BOOL)canBecomeKeyWindow {
    return NO;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *result = [super hitTest:point withEvent:event];
    if (self.interactiveCard && result && [result isDescendantOfView:self.interactiveCard]) {
        return result;
    }
    return nil;
}

@end

@implementation AxsDropPreviewManager

+ (instancetype)shared {
    static AxsDropPreviewManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (UIWindowScene *)activeWindowScene {
    UIWindowScene *fallbackScene = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            if (scene.activationState == UISceneActivationStateForegroundActive) {
                return (UIWindowScene *)scene;
            }
            if (!fallbackScene) {
                fallbackScene = (UIWindowScene *)scene;
            }
        }
    }
    return fallbackScene;
}

- (void)teardownWindow {
    if (self.previewWindow) {
        self.previewWindow.hidden = YES;
        self.previewWindow.rootViewController = nil;
        self.previewWindow = nil;
    }
    self.previewCard = nil;
    self.dismissing = NO;
}

- (void)showPreview {
    AxsDropApplyPreferences();
    self.token += 1;
    NSUInteger token = self.token;
    if (AxsDropCurrentAnimator) {
        [AxsDropCurrentAnimator stop];
    }
    [self teardownWindow];
    UIWindowScene *scene = [self activeWindowScene];
    CGRect bounds;
    AxsDropPreviewBannerWindow *window;
    if (scene) {
        bounds = scene.coordinateSpace.bounds;
        window = [[AxsDropPreviewBannerWindow alloc] initWithWindowScene:scene];
    } else {
        bounds = [UIScreen mainScreen].bounds;
        window = [[AxsDropPreviewBannerWindow alloc] initWithFrame:bounds];
    }
    window.frame = bounds;
    window.windowLevel = UIWindowLevelStatusBar + 50.0;
    window.backgroundColor = [UIColor clearColor];
    UIViewController *rootViewController = [[UIViewController alloc] init];
    rootViewController.view.backgroundColor = [UIColor clearColor];
    rootViewController.view.frame = bounds;
    window.rootViewController = rootViewController;
    window.hidden = NO;
    [window layoutIfNeeded];
    double cardY = CGRectGetMaxY(AxsDropCutoutRect(window)) + 10.0;
    NSArray *sampleColors = @[
        [UIColor colorWithRed:0.039 green:0.518 blue:1.0 alpha:1.0],
        [UIColor colorWithRed:0.188 green:0.82 blue:0.345 alpha:1.0],
        [UIColor colorWithRed:1.0 green:0.176 blue:0.333 alpha:1.0],
        [UIColor colorWithRed:1.0 green:0.584 blue:0.0 alpha:1.0],
        [UIColor colorWithRed:0.686 green:0.322 blue:0.871 alpha:1.0],
    ];
    UIColor *sampleColor = sampleColors[self.sampleIndex % sampleColors.count];
    self.sampleIndex += 1;
    self.sampleColor = sampleColor;
    double cardWidth = fmin(CGRectGetWidth(bounds) - 24.0, 390.0);
    double cardHeight = 78.0;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake((long)((CGRectGetWidth(bounds) - cardWidth) * 0.5), cardY, cardWidth, cardHeight)];
    card.backgroundColor = [UIColor clearColor];
    card.layer.cornerRadius = 26.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOpacity = 0.24;
    card.layer.shadowRadius = 18.0;
    card.layer.shadowOffset = CGSizeMake(0.0, 8.0);
    UIVisualEffectView *blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:(UIBlurEffectStyle)10]];
    blurView.frame = card.bounds;
    blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    blurView.layer.cornerRadius = 26.0;
    blurView.layer.cornerCurve = kCACornerCurveContinuous;
    blurView.clipsToBounds = YES;
    [card addSubview:blurView];
    UIView *iconBackgroundView = [[UIView alloc] initWithFrame:CGRectMake(14.0, 19.0, 40.0, 40.0)];
    iconBackgroundView.backgroundColor = sampleColor;
    iconBackgroundView.layer.cornerRadius = 10.0;
    iconBackgroundView.layer.cornerCurve = kCACornerCurveContinuous;
    UIImageView *iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"bell.fill"]];
    iconView.tintColor = [UIColor whiteColor];
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.frame = CGRectInset(iconBackgroundView.bounds, 9.0, 9.0);
    [iconBackgroundView addSubview:iconView];
    [blurView.contentView addSubview:iconBackgroundView];
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(66.0, 17.0, cardWidth - 122.0, 20.0)];
    titleLabel.text = @"灵动水滴";
    titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    titleLabel.textColor = [UIColor labelColor];
    [blurView.contentView addSubview:titleLabel];
    UILabel *timeLabel = [[UILabel alloc] initWithFrame:CGRectMake(cardWidth - 56.0, 17.0, 42.0, 18.0)];
    timeLabel.text = @"刚刚";
    timeLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    timeLabel.textColor = [UIColor secondaryLabelColor];
    timeLabel.textAlignment = NSTextAlignmentRight;
    [blurView.contentView addSubview:timeLabel];
    UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(66.0, 39.0, cardWidth - 82.0, 20.0)];
    subtitleLabel.text = @"上滑拉出液桥 • 倾斜摆动";
    subtitleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular];
    subtitleLabel.textColor = [UIColor secondaryLabelColor];
    [blurView.contentView addSubview:subtitleLabel];
    [card addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePreviewPan:)]];
    [card addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)]];
    [rootViewController.view addSubview:card];
    window.interactiveCard = card;
    self.previewWindow = window;
    self.previewCard = card;
    self.restingCardFrame = card.frame;
    self.dismissing = NO;
    self.dragging = NO;
    UIColor *color = nil;
    if (AxsDropDropletColorMode == 1) {
        color = sampleColor;
    } else if (AxsDropDropletColorMode == 2) {
        color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
    }
    if (!AxsDropShouldPause()) {
        AxsDropCurrentAnimator = [[AxsDropDropletAnimator alloc] init];
        [AxsDropCurrentAnimator startEntryForView:card dropletColor:color];
    } else {
        card.transform = CGAffineTransformMakeTranslation(0.0, -(cardY + cardHeight));
        card.alpha = 0.0;
        [UIView animateWithDuration:0.32
                              delay:0.0
             usingSpringWithDamping:0.86
              initialSpringVelocity:0.6
                            options:0
                         animations:^{
                             card.transform = CGAffineTransformIdentity;
                             card.alpha = 1.0;
                         }
                         completion:nil];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3600000000LL), dispatch_get_main_queue(), ^{
        if (self.token == token && !self.dismissing && !self.dragging && self.previewWindow) {
            [self dismissPreviewFromSwipe:NO];
        }
    });
}

- (void)handlePreviewPan:(UIPanGestureRecognizer *)gesture {
    if (self.dismissing || !self.previewCard || !self.previewWindow || AxsDropCurrentAnimator) {
        return;
    }
    UIView *card = self.previewCard;
    AxsDropPreviewBannerWindow *window = self.previewWindow;
    UIColor *color = nil;
    if (AxsDropDropletColorMode == 2) {
        color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
    } else if (AxsDropDropletColorMode == 1) {
        color = self.sampleColor;
    }
    if (gesture.state == UIGestureRecognizerStateBegan) {
        self.dragging = YES;
    } else if (gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint translation = [gesture translationInView:window];
        double offsetY;
        if (translation.y < 0.0) {
            offsetY = translation.y * 0.78;
            if (offsetY <= -68.0) {
                offsetY = -68.0;
            }
        } else {
            offsetY = fmin(translation.y * 0.25, 16.0);
        }
        card.transform = CGAffineTransformMakeTranslation(0.0, offsetY);
        [[AxsDropMagneticNeckController shared] updateInteractiveCard:card
                                                                window:window
                                                            upwardPull:fmax(-translation.y, 0.0)
                                                              cardTopY:offsetY + CGRectGetMinY(self.restingCardFrame)
                                                              cardMidX:CGRectGetMidX(self.restingCardFrame)
                                                             cardWidth:CGRectGetWidth(self.restingCardFrame)
                                                             tintColor:color];
    } else if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled || gesture.state == UIGestureRecognizerStateFailed) {
        self.dragging = NO;
        CGPoint translation = [gesture translationInView:window];
        CGPoint velocity = [gesture velocityInView:window];
        if (translation.y < -26.0 || velocity.y < -240.0) {
            [[AxsDropMagneticNeckController shared] cancelImmediate];
            [self dismissPreviewFromSwipe:YES];
        } else {
            [[AxsDropMagneticNeckController shared] beginCollapse];
            [UIView animateWithDuration:0.32
                                  delay:0.0
                 usingSpringWithDamping:0.78
                  initialSpringVelocity:0.5
                                options:0
                             animations:^{
                                 card.transform = CGAffineTransformIdentity;
                             }
                             completion:nil];
            NSUInteger token = self.token;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2200000000LL), dispatch_get_main_queue(), ^{
                if (self.token == token && !self.dismissing && !self.dragging && self.previewWindow) {
                    [self dismissPreviewFromSwipe:NO];
                }
            });
        }
    }
}

- (void)handleTap:(UITapGestureRecognizer *)gesture {
    [self dismissPreviewFromSwipe:YES];
}

- (void)dismissPreviewFromSwipe:(BOOL)fromSwipe {
    if (self.dismissing || !self.previewWindow || !self.previewCard) {
        return;
    }
    self.dismissing = YES;
    self.dragging = NO;
    [[AxsDropMagneticNeckController shared] cancelImmediate];
    NSUInteger token = self.token;
    UIView *card = self.previewCard;
    UIColor *color = nil;
    if (AxsDropDropletColorMode == 2) {
        color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
    } else if (AxsDropDropletColorMode == 1) {
        color = self.sampleColor;
    }
    if (!AxsDropShouldPause() && (AxsDropAnimateDismiss & 1)) {
        if (AxsDropCurrentAnimator) {
            [AxsDropCurrentAnimator stop];
        }
        AxsDropDropletAnimator *animator = [[AxsDropDropletAnimator alloc] init];
        __weak AxsDropPreviewManager *weakSelf = self;
        animator.completionHandler = ^{
            AxsDropPreviewManager *strongSelf = weakSelf;
            if (strongSelf && strongSelf.token == token) {
                [strongSelf teardownWindow];
            }
        };
        AxsDropCurrentAnimator = animator;
        [animator startExitForView:card fromSwipe:fromSwipe dropletColor:color];
    } else {
        __weak AxsDropPreviewManager *weakSelf = self;
        [UIView animateWithDuration:0.24
                         animations:^{
                             card.transform = CGAffineTransformMakeTranslation(0.0, -140.0);
                             card.alpha = 0.0;
                         }
                         completion:^(BOOL finished) {
                             AxsDropPreviewManager *strongSelf = weakSelf;
                             if (strongSelf && strongSelf.token == token) {
                                 [strongSelf teardownWindow];
                             }
                         }];
    }
}

@end
