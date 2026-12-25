#import "AxsDropInternal.h"

#import <objc/runtime.h>
#import <math.h>

extern void MSHookMessageEx(Class cls, SEL selector, IMP replacement, IMP *result);

@interface NSObject (AxsDropPresentable)
- (UIViewController *)notificationViewController;
- (UIViewController *)viewController;
@end

static void (*AxsDropOrigPresentableWillAppear)(id, SEL, id);
static void (*AxsDropOrigPresentableWillDisappear)(id, SEL, id, id);
static void (*AxsDropOrigViewWillAppear)(id, SEL, BOOL);
static __weak id AxsDropLastPresentable;
static double AxsDropLastPresentableTime;

static UIView *AxsDropViewForPresentable(id presentable) {
    if (!presentable) {
        return nil;
    }
    UIViewController *viewController = nil;
    @try {
        if ([presentable respondsToSelector:@selector(notificationViewController)]) {
            viewController = [presentable notificationViewController];
        } else {
            id value = [presentable valueForKey:@"notificationViewController"];
            if ([value isKindOfClass:[UIViewController class]]) {
                viewController = value;
            }
        }
    } @catch (NSException *exception) {
        viewController = nil;
    }
    if (!viewController) {
        if ([presentable respondsToSelector:@selector(viewController)] && [presentable viewController]) {
            viewController = [presentable viewController];
        } else if ([presentable isKindOfClass:[UIViewController class]]) {
            viewController = presentable;
        } else {
            return nil;
        }
    }
    return viewController.viewIfLoaded ?: viewController.view;
}

static void AxsDropStartEntry(UIView *view, id owner) {
    if (!view || !view.window || AxsDropShouldPause() || AxsDropIsExcluded(owner)) {
        return;
    }
    double now = CACurrentMediaTime();
    NSNumber *lastStartTime = objc_getAssociatedObject(view, AxsDropThrottleAssociationKey);
    if (lastStartTime && now - lastStartTime.doubleValue < 0.6) {
        return;
    }
    objc_setAssociatedObject(view, AxsDropThrottleAssociationKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [[AxsDropMagneticNeckController shared] cancelImmediate];
    if (AxsDropCurrentAnimator) {
        [AxsDropCurrentAnimator stop];
    }
    UIColor *color = AxsDropDropletColorForOwner(owner, view);
    [[AxsDropMagneticNeckController shared] attachToBannerView:view dropletColor:color];
    AxsDropCurrentAnimator = [[AxsDropDropletAnimator alloc] init];
    [AxsDropCurrentAnimator startEntryForView:view dropletColor:color];
}

static void AxsDropRetryPresentable(id presentable, NSInteger attempt) {
    if (!presentable || (AxsDropLastPresentable && AxsDropLastPresentable != presentable)) {
        return;
    }
    UIView *view = AxsDropViewForPresentable(presentable);
    if (view && view.window && !CGRectIsEmpty(view.bounds)) {
        AxsDropStartEntry(view, presentable);
        return;
    }
    if (attempt < 15) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 12000000LL), dispatch_get_main_queue(), ^{
            AxsDropRetryPresentable(presentable, attempt + 1);
        });
    }
}

static BOOL AxsDropIsBannerContext(UIViewController *viewController) {
    if (!viewController) {
        return NO;
    }
    UIWindow *window = viewController.viewIfLoaded.window;
    if (window && [NSStringFromClass([window class]) localizedCaseInsensitiveContainsString:@"banner"]) {
        return YES;
    }
    for (UIViewController *parent = viewController.parentViewController; parent; parent = parent.parentViewController) {
        NSString *className = NSStringFromClass([parent class]);
        if ([className localizedCaseInsensitiveContainsString:@"banner"] || [className hasPrefix:@"BN"] || [className localizedCaseInsensitiveContainsString:@"presentable"]) {
            return YES;
        }
    }
    return NO;
}

static void AxsDropRetryViewController(UIViewController *viewController, NSInteger attempt) {
    if (!viewController) {
        return;
    }
    UIView *view = viewController.viewIfLoaded;
    if (view && view.window && !CGRectIsEmpty(view.bounds)) {
        if (!AxsDropIsBannerContext(viewController)) {
            return;
        }
        AxsDropStartEntry(view, viewController);
        return;
    }
    if (attempt < 15) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 12000000LL), dispatch_get_main_queue(), ^{
            AxsDropRetryViewController(viewController, attempt + 1);
        });
    }
}

static void AxsDropPresentableWillAppear(id self, SEL _cmd, id presentable) {
    if (!AxsDropShouldPause() && !AxsDropIsExcluded(presentable)) {
        AxsDropLastPresentable = presentable;
        AxsDropLastPresentableTime = CACurrentMediaTime();
    }
    AxsDropOrigPresentableWillAppear(self, _cmd, presentable);
    if (!AxsDropShouldPause() && !AxsDropIsExcluded(presentable)) {
        UIView *view = AxsDropViewForPresentable(presentable);
        if (view && view.window && !CGRectIsEmpty(view.bounds)) {
            AxsDropStartEntry(view, presentable);
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            AxsDropRetryPresentable(presentable, 0);
        });
    }
}

static void AxsDropPresentableWillDisappear(id self, SEL _cmd, id presentable, id reason) {
    if (!AxsDropShouldPause() && (AxsDropAnimateDismiss & 1) && !AxsDropIsExcluded(presentable)) {
        NSString *reasonString = reason ? [reason lowercaseString] : @"";
        BOOL isTapLike = [reasonString containsString:@"tap"] || [reasonString containsString:@"action"] || [reasonString containsString:@"open"] || [reasonString containsString:@"launch"] || [reasonString containsString:@"select"] || [reasonString containsString:@"longlook"] || [reasonString containsString:@"expand"];
        BOOL fromSwipe = [reasonString containsString:@"gesture"] || [reasonString containsString:@"drag"] || [reasonString containsString:@"pan"] || [reasonString containsString:@"swipe"] || [reasonString containsString:@"user"];
        BOOL isReplace = [reasonString containsString:@"replace"] || [reasonString containsString:@"supersed"] || [reasonString containsString:@"preempt"];
        double now = CACurrentMediaTime();
        if (AxsDropLastPresentable && AxsDropLastPresentable != presentable) {
            if (!AxsDropCurrentAnimator || AxsDropCurrentAnimator.exiting) {
                isReplace = isReplace || now - AxsDropLastPresentableTime < 0.45;
            } else {
                isReplace = YES;
            }
        }
        [[AxsDropMagneticNeckController shared] cancelImmediate];
        if (!isTapLike && !isReplace) {
            UIView *view = AxsDropViewForPresentable(presentable);
            if (view && view.window) {
                if (AxsDropCurrentAnimator) {
                    [AxsDropCurrentAnimator stop];
                }
                UIColor *color = nil;
                if (AxsDropDropletColorMode == 1) {
                    color = objc_getAssociatedObject(view, AxsDropColorAssociationKey) ?: AxsDropDropletColorForOwner(presentable, view);
                } else if (AxsDropDropletColorMode == 2) {
                    color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
                }
                AxsDropCurrentAnimator = [[AxsDropDropletAnimator alloc] init];
                [AxsDropCurrentAnimator startExitForView:view fromSwipe:fromSwipe dropletColor:color];
            }
        } else if (!isTapLike && isReplace) {
            UIView *view = AxsDropViewForPresentable(presentable);
            if (view && view.window) {
                UIView *container = AxsDropClimbContainer(AxsDropFindCardView(view, view.window), view.window);
                if (container && (!AxsDropCurrentAnimator || AxsDropCurrentAnimator.hideContainer != container)) {
                    [UIView performWithoutAnimation:^{
                        container.hidden = YES;
                        container.alpha = 0.0;
                    }];
                }
            }
        } else if (AxsDropCurrentAnimator) {
            [AxsDropCurrentAnimator stop];
        }
    }
    AxsDropOrigPresentableWillDisappear(self, _cmd, presentable, reason);
}

static void AxsDropViewWillAppear(id self, SEL _cmd, BOOL animated) {
    AxsDropOrigViewWillAppear(self, _cmd, animated);
    if (AxsDropShouldPause() || AxsDropIsExcluded(self)) {
        return;
    }
    UIView *view = [(UIViewController *)self viewIfLoaded];
    if (view && view.window && !CGRectIsEmpty(view.bounds) && AxsDropIsBannerContext(self)) {
        AxsDropStartEntry(view, self);
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        AxsDropRetryViewController(self, 0);
    });
}

static void AxsDropTestPreviewCallback(CFNotificationCenterRef center, void *observer, CFNotificationName name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[AxsDropPreviewManager shared] showPreview];
    });
}

__attribute__((constructor)) static void AxsDropInitialize(void) {
    AxsDropConfig *config = [AxsDropConfig axs_drop_shared];
    AxsDropApplyPreferences();
    [[NSNotificationCenter defaultCenter] addObserverForName:@"com.axs.drop.preferences-changed"
                                                      object:config
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *notification) {
                                                      AxsDropApplyPreferences();
                                                  }];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, AxsDropTestPreviewCallback, CFSTR("com.axs.drop.test-preview"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    Class bannerDestinationClass = objc_getClass("SBNotificationBannerDestination");
    MSHookMessageEx(bannerDestinationClass, @selector(presentableWillAppearAsBanner:), (IMP)AxsDropPresentableWillAppear, (IMP *)&AxsDropOrigPresentableWillAppear);
    MSHookMessageEx(bannerDestinationClass, @selector(presentableWillDisappearAsBanner:withReason:), (IMP)AxsDropPresentableWillDisappear, (IMP *)&AxsDropOrigPresentableWillDisappear);
    MSHookMessageEx(objc_getClass("NCNotificationShortLookViewController"), @selector(viewWillAppear:), (IMP)AxsDropViewWillAppear, (IMP *)&AxsDropOrigViewWillAppear);
}
