#import "AxsDropInternal.h"

#import <objc/runtime.h>
#import <math.h>

@interface UIImage (AxsDropIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(NSInteger)format scale:(double)scale;
@end

BOOL AxsDropEnabled = NO;
BOOL AxsDropAnimateDismiss = YES;
BOOL AxsDropBloomRimEnabled = YES;
BOOL AxsDropIslandRecoilEnabled = YES;
BOOL AxsDropMagneticSwipeNeckEnabled = YES;
BOOL AxsDropGyroCurveEnabled = YES;
BOOL AxsDropHapticsEnabled = YES;
BOOL AxsDropPauseInLowPowerMode = YES;
BOOL AxsDropPauseInLandscape = YES;
BOOL AxsDropExcludedAppsEnabled = YES;
NSInteger AxsDropPhysicsPreset = 1;
NSInteger AxsDropDropletColorMode = 1;
NSInteger AxsDropHapticStrength = 0;
double AxsDropEntryDuration = 0.48;
double AxsDropDropletAmplitude = 1.0;
double AxsDropBloomRimWidth = 1.4;
double AxsDropBloomRimDuration = 0.38;
double AxsDropIslandRecoilIntensity = 1.0;
double AxsDropMagneticNeckStrength = 1.0;
double AxsDropGyroCurveIntensity = 1.0;
UIColor *AxsDropCustomDropletColor;
NSSet *AxsDropExcludedBundleIDs;
AxsDropDropletAnimator *AxsDropCurrentAnimator;
CGRect AxsDropCachedCardRect;
double AxsDropCachedCardCornerRadius = 26.0;
const void *AxsDropColorAssociationKey = &AxsDropColorAssociationKey;
const void *AxsDropPanAssociationKey = &AxsDropPanAssociationKey;
const void *AxsDropThrottleAssociationKey = &AxsDropThrottleAssociationKey;

static NSCache *AxsDropIconColorCache;

BOOL AxsDropShouldPause(void) {
    if (AxsDropEnabled == 1 && !UIAccessibilityIsReduceMotionEnabled()) {
        if (AxsDropPauseInLowPowerMode == 1) {
            return [[NSProcessInfo processInfo] isLowPowerModeEnabled];
        }
        return NO;
    }
    return YES;
}

id AxsDropSafeValueForKey(id object, NSString *key) {
    if (object && key && [object respondsToSelector:NSSelectorFromString(key)]) {
        @try {
            return [object valueForKey:key];
        } @catch (NSException *exception) {
            return nil;
        }
    }
    return nil;
}

static id AxsDropNotificationRequest(id object) {
    id request = AxsDropSafeValueForKey(object, @"notificationRequest");
    if (!request) {
        id viewController = AxsDropSafeValueForKey(object, @"notificationViewController");
        if (viewController) {
            request = AxsDropSafeValueForKey(viewController, @"notificationRequest");
        }
    }
    return request;
}

static NSString *AxsDropSectionIdentifier(id object) {
    id sectionIdentifier = AxsDropSafeValueForKey(AxsDropNotificationRequest(object), @"sectionIdentifier");
    if (![sectionIdentifier isKindOfClass:[NSString class]] || [sectionIdentifier length] == 0) {
        return nil;
    }
    return sectionIdentifier;
}

BOOL AxsDropIsExcluded(id object) {
    if (AxsDropExcludedAppsEnabled == 1 && AxsDropExcludedBundleIDs.count > 0) {
        if (!object) {
            return NO;
        }
        NSString *sectionIdentifier = AxsDropSectionIdentifier(object);
        if (!sectionIdentifier) {
            return NO;
        }
        return [AxsDropExcludedBundleIDs containsObject:sectionIdentifier];
    }
    return NO;
}

UIView *AxsDropFindCardView(UIView *view, UIWindow *window) {
    if (!view || !window) {
        return view;
    }
    CGRect windowBounds = window.bounds;
    CGRect viewRect = [view convertRect:view.bounds toCoordinateSpace:window.coordinateSpace];
    if (CGRectGetHeight(viewRect) >= 34.0 && CGRectGetHeight(viewRect) < CGRectGetHeight(windowBounds) * 0.5 && CGRectGetWidth(viewRect) >= 120.0) {
        return view;
    }
    NSMutableArray *queue = [NSMutableArray arrayWithObject:view];
    double minimumWidth = CGRectGetWidth(windowBounds) * 0.55;
    for (NSUInteger visited = 0; queue.count > 0 && visited < 45; visited++) {
        UIView *current = queue.firstObject;
        [queue removeObjectAtIndex:0];
        for (UIView *subview in current.subviews) {
            CGRect subviewRect = [subview convertRect:subview.bounds toCoordinateSpace:window.coordinateSpace];
            if (CGRectGetWidth(subviewRect) >= minimumWidth && CGRectGetHeight(subviewRect) >= 42.0 && CGRectGetHeight(subviewRect) <= 260.0) {
                return subview;
            }
            [queue addObject:subview];
        }
    }
    return view;
}

UIView *AxsDropClimbContainer(UIView *view, UIWindow *window) {
    if (!view || !window) {
        return view;
    }
    double windowHeight = CGRectGetHeight(window.bounds);
    UIView *container = view;
    UIView *ancestor = view.superview;
    while (ancestor && ancestor != window) {
        CGRect ancestorBounds = ancestor.bounds;
        if (CGRectGetHeight(ancestorBounds) < 30.0 || CGRectGetHeight(ancestorBounds) >= windowHeight * 0.5 || CGRectGetWidth(ancestorBounds) < 120.0) {
            break;
        }
        container = ancestor;
        ancestor = ancestor.superview;
    }
    return container;
}

CGRect AxsDropCutoutRect(UIWindow *window) {
    CGRect bounds = window.bounds;
    double width = CGRectGetWidth(bounds);
    double height = CGRectGetHeight(bounds);
    double topInset = window.safeAreaInsets.top;
    if (width > height) {
        return CGRectMake(width * 0.5 - 56.0, 4.0, 112.0, 24.0);
    }
    if (topInset >= 52.0) {
        return CGRectMake(width * 0.5 - 63.0, 11.0, 126.0, 37.0);
    }
    if (topInset >= 40.0) {
        return CGRectMake(width * 0.5 - 56.0, 0.0, 112.0, 30.0);
    }
    return CGRectMake(width * 0.5 - 52.0, 4.0, 104.0, 24.0);
}

UIImpactFeedbackGenerator *AxsDropMakeHapticGenerator(void) {
    if (AxsDropHapticsEnabled != 1) {
        return nil;
    }
    static const NSInteger styles[3] = {0, 1, 4};
    NSInteger style = 3;
    if ((NSUInteger)(AxsDropHapticStrength - 1) < 3) {
        style = styles[AxsDropHapticStrength - 1];
    }
    UIImpactFeedbackGenerator *generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:(UIImpactFeedbackStyle)style];
    [generator prepare];
    return generator;
}

static double AxsDropClampedValue(double value, double minimum, double maximum) {
    if (value <= minimum) {
        value = minimum;
    }
    return fmin(value, maximum);
}

static BOOL AxsDropBoolPreference(NSDictionary *snapshot, NSString *key, BOOL defaultValue) {
    id value = snapshot[key];
    if (!value) {
        return defaultValue;
    }
    return [value boolValue];
}

static double AxsDropDoublePreference(NSDictionary *snapshot, NSString *key, double defaultValue, double minimum, double maximum) {
    id value = snapshot[key];
    if (!value) {
        return defaultValue;
    }
    return AxsDropClampedValue([value doubleValue], minimum, maximum);
}

static UIColor *AxsDropColorFromHexString(NSString *hexString) {
    UIColor *fallback = [UIColor colorWithRed:0.039 green:0.518 blue:1.0 alpha:1.0];
    if (![hexString isKindOfClass:[NSString class]] || hexString.length == 0) {
        return fallback;
    }
    NSString *trimmed = [[hexString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([trimmed hasPrefix:@"#"]) {
        trimmed = [trimmed substringFromIndex:1];
    }
    if (trimmed.length != 6) {
        return fallback;
    }
    unsigned int rgb = 0;
    if (![[NSScanner scannerWithString:trimmed] scanHexInt:&rgb]) {
        return fallback;
    }
    return [UIColor colorWithRed:((rgb >> 16) & 0xff) / 255.0 green:((rgb >> 8) & 0xff) / 255.0 blue:(rgb & 0xff) / 255.0 alpha:1.0];
}

void AxsDropApplyPreferences(void) {
    NSDictionary *snapshot = [[AxsDropConfig axs_drop_shared] axs_drop_snapshot];
    AxsDropEnabled = AxsDropBoolPreference(snapshot, @"enabled", NO);
    AxsDropAnimateDismiss = AxsDropBoolPreference(snapshot, @"animateDismiss", YES);
    id physicsPreset = snapshot[@"physicsPreset"];
    AxsDropPhysicsPreset = physicsPreset ? [physicsPreset integerValue] : 1;
    if (AxsDropPhysicsPreset == 0) {
        AxsDropEntryDuration = 0.34;
        AxsDropDropletAmplitude = 0.75;
    } else if (AxsDropPhysicsPreset == 1) {
        AxsDropEntryDuration = 0.48;
        AxsDropDropletAmplitude = 1.0;
    } else if (AxsDropPhysicsPreset == 2) {
        AxsDropEntryDuration = 0.58;
        AxsDropDropletAmplitude = 1.38;
    } else {
        AxsDropEntryDuration = AxsDropDoublePreference(snapshot, @"entryDuration", 0.48, 0.25, 0.9);
        AxsDropDropletAmplitude = AxsDropDoublePreference(snapshot, @"dropletAmplitude", 1.0, 0.4, 1.6);
    }
    id dropletColorMode = snapshot[@"dropletColorMode"];
    AxsDropDropletColorMode = dropletColorMode ? [dropletColorMode integerValue] : 1;
    if ((NSUInteger)AxsDropDropletColorMode >= 3) {
        AxsDropDropletColorMode = 1;
    }
    id customDropletColorHex = snapshot[@"customDropletColorHex"];
    if (![customDropletColorHex isKindOfClass:[NSString class]]) {
        customDropletColorHex = @"#0A84FF";
    }
    AxsDropCustomDropletColor = AxsDropColorFromHexString(customDropletColorHex);
    AxsDropBloomRimEnabled = AxsDropBoolPreference(snapshot, @"bloomRimEnabled", YES);
    AxsDropBloomRimWidth = AxsDropDoublePreference(snapshot, @"bloomRimWidth", 1.4, 0.8, 3.0);
    AxsDropBloomRimDuration = AxsDropDoublePreference(snapshot, @"bloomRimDuration", 0.38, 0.2, 0.75);
    AxsDropIslandRecoilEnabled = AxsDropBoolPreference(snapshot, @"islandRecoilEnabled", YES);
    AxsDropIslandRecoilIntensity = AxsDropDoublePreference(snapshot, @"islandRecoilIntensity", 1.0, 0.3, 2.0);
    AxsDropMagneticSwipeNeckEnabled = AxsDropBoolPreference(snapshot, @"magneticSwipeNeckEnabled", YES);
    AxsDropMagneticNeckStrength = AxsDropDoublePreference(snapshot, @"magneticNeckStrength", 1.0, 0.5, 2.0);
    AxsDropGyroCurveEnabled = AxsDropBoolPreference(snapshot, @"gyroCurveEnabled", YES);
    AxsDropGyroCurveIntensity = AxsDropDoublePreference(snapshot, @"gyroCurveIntensity", 1.0, 0.3, 2.0);
    AxsDropHapticsEnabled = AxsDropBoolPreference(snapshot, @"hapticsEnabled", YES);
    id hapticStrength = snapshot[@"hapticStrength"];
    AxsDropHapticStrength = hapticStrength ? [hapticStrength integerValue] : 0;
    AxsDropPauseInLowPowerMode = AxsDropBoolPreference(snapshot, @"pauseInLowPowerMode", YES);
    AxsDropPauseInLandscape = AxsDropBoolPreference(snapshot, @"pauseInLandscape", YES);
    AxsDropExcludedAppsEnabled = AxsDropBoolPreference(snapshot, @"excludedAppsEnabled", YES);
    id excludedBundleIDs = snapshot[@"excludedBundleIDs"];
    if (![excludedBundleIDs isKindOfClass:[NSArray class]]) {
        AxsDropExcludedBundleIDs = [NSSet set];
    } else {
        NSMutableSet *filtered = [NSMutableSet set];
        for (id bundleID in excludedBundleIDs) {
            if ([bundleID isKindOfClass:[NSString class]] && [bundleID length] > 0) {
                [filtered addObject:bundleID];
            }
        }
        AxsDropExcludedBundleIDs = [filtered copy];
    }
}

static UIImage *AxsDropIconImageFromViewTree(UIView *view) {
    UIWindow *window = view.window;
    if (!window) {
        return nil;
    }
    UIView *container = AxsDropFindCardView(view, window);
    if (!container) {
        return nil;
    }
    CGRect containerRect = [container convertRect:container.bounds toCoordinateSpace:window.coordinateSpace];
    if (CGRectIsEmpty(containerRect)) {
        return nil;
    }
    NSMutableArray *queue = [NSMutableArray arrayWithObject:container];
    UIImage *bestImage = nil;
    double bestScore = -1.0;
    for (NSUInteger visited = 0; queue.count > 0 && visited < 75; visited++) {
        UIView *current = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if ([current isKindOfClass:[UIImageView class]]) {
            UIImage *image = [(UIImageView *)current image];
            if (image && image.CGImage) {
                CGRect imageRect = [current convertRect:current.bounds toCoordinateSpace:window.coordinateSpace];
                double width = CGRectGetWidth(imageRect);
                double height = CGRectGetHeight(imageRect);
                if (width >= 18.0 && width <= 56.0 && height >= 18.0 && height <= 56.0) {
                    double ratio = width / fmax(height, 1.0);
                    if (ratio >= 0.78 && ratio <= 1.28) {
                        double normalizedX = (CGRectGetMidX(imageRect) - CGRectGetMinX(containerRect)) / fmax(CGRectGetWidth(containerRect), 1.0);
                        double score = (normalizedX < 0.35 || normalizedX >= 0.65) ? 40.0 : 0.0;
                        score += 30.0 - fabs(width - 38.0);
                        if (bestScore < score) {
                            bestImage = image;
                            bestScore = score;
                        }
                    }
                }
            }
        }
        for (UIView *subview in current.subviews) {
            [queue addObject:subview];
        }
    }
    return bestImage;
}

static UIColor *AxsDropDominantColorFromImage(UIImage *image) {
    CGImageRef cgImage = image.CGImage;
    if (!cgImage) {
        return nil;
    }
    unsigned char pixels[1024];
    memset(pixels, 0, sizeof(pixels));
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, 16, 16, 8, 64, colorSpace, 0x4001);
    CGColorSpaceRelease(colorSpace);
    if (!context) {
        return nil;
    }
    CGContextSetInterpolationQuality(context, (CGInterpolationQuality)2);
    CGContextDrawImage(context, CGRectMake(0.0, 0.0, 16.0, 16.0), cgImage);
    CGContextRelease(context);
    double bucketWeights[24] = {0};
    double bucketRed[24] = {0};
    double bucketGreen[24] = {0};
    double bucketBlue[24] = {0};
    double totalRed = 0.0;
    double totalGreen = 0.0;
    double totalBlue = 0.0;
    double pixelCount = 0.0;
    double totalWeight = 0.0;
    for (NSUInteger offset = 0; offset < 1024; offset += 4) {
        double alpha = pixels[offset + 3] / 255.0;
        if (alpha < 0.55) {
            continue;
        }
        double red = fmin((pixels[offset] / 255.0) / alpha, 1.0);
        double green = fmin((pixels[offset + 1] / 255.0) / alpha, 1.0);
        double blue = fmin((pixels[offset + 2] / 255.0) / alpha, 1.0);
        double maximum = fmax(red, fmax(green, blue));
        double minimum = fmin(red, fmin(green, blue));
        double delta = maximum - minimum;
        double saturation = maximum <= 0.001 ? 0.0 : delta / maximum;
        totalRed += red;
        totalGreen += green;
        totalBlue += blue;
        pixelCount += 1.0;
        if (maximum >= 0.14 && saturation >= 0.18) {
            double hue = 0.0;
            if (delta > 0.0001) {
                if (maximum == red) {
                    hue = fmod((green - blue) / delta, 6.0);
                } else if (maximum == green) {
                    hue = (blue - red) / delta + 2.0;
                } else {
                    hue = (red - green) / delta + 4.0;
                }
                hue *= 60.0;
                if (hue < 0.0) {
                    hue += 360.0;
                }
            }
            NSInteger bucket = (NSInteger)(hue / 15.0) % 24;
            if (bucket < 0) {
                bucket += 24;
            }
            double weight = (0.35 + 0.65 * maximum) * saturation * saturation;
            bucketWeights[bucket] += weight;
            bucketRed[bucket] += weight * red;
            bucketGreen[bucket] += weight * green;
            bucketBlue[bucket] += weight * blue;
            totalWeight += weight;
        }
    }
    if (totalWeight > 1.2) {
        NSInteger bestBucket = 0;
        double bestSmoothedWeight = -1.0;
        for (NSInteger bucket = 0; bucket < 24; bucket++) {
            NSInteger previous = bucket == 0 ? 23 : bucket - 1;
            NSInteger next = bucket == 23 ? 0 : bucket + 1;
            double smoothedWeight = bucketWeights[bucket] + 0.45 * (bucketWeights[previous] + bucketWeights[next]);
            if (smoothedWeight > bestSmoothedWeight) {
                bestBucket = bucket;
                bestSmoothedWeight = smoothedWeight;
            }
        }
        NSInteger previous = (bestBucket + 23) % 24;
        NSInteger next = (bestBucket + 1) % 24;
        double smoothedWeight = bucketWeights[bestBucket] + 0.45 * (bucketWeights[previous] + bucketWeights[next]);
        if (smoothedWeight > 0.001) {
            UIColor *color = [UIColor colorWithRed:(bucketRed[bestBucket] + 0.45 * (bucketRed[previous] + bucketRed[next])) / smoothedWeight
                                             green:(bucketGreen[bestBucket] + 0.45 * (bucketGreen[previous] + bucketGreen[next])) / smoothedWeight
                                              blue:(bucketBlue[bestBucket] + 0.45 * (bucketBlue[previous] + bucketBlue[next])) / smoothedWeight
                                             alpha:1.0];
            CGFloat hue = 0.0;
            CGFloat saturation = 0.0;
            CGFloat brightness = 0.0;
            CGFloat alpha = 1.0;
            if ([color getHue:&hue saturation:&saturation brightness:&brightness alpha:&alpha]) {
                saturation = AxsDropClampedValue(saturation, 0.58, 0.92);
                brightness = AxsDropClampedValue(brightness, 0.52, 0.94);
                color = [UIColor colorWithHue:hue saturation:saturation brightness:brightness alpha:1.0];
            }
            return color;
        }
    }
    if (pixelCount <= 0.5) {
        return nil;
    }
    double luma = (0.299 * totalRed + 0.587 * totalGreen + 0.114 * totalBlue) / pixelCount;
    if (luma < 0.28) {
        return [UIColor blackColor];
    }
    return [UIColor colorWithWhite:AxsDropClampedValue(luma, 0.45, 0.84) alpha:1.0];
}

UIColor *AxsDropDropletColorForOwner(id owner, UIView *view) {
    if (AxsDropDropletColorMode == 0) {
        return nil;
    }
    if (AxsDropDropletColorMode == 2) {
        UIColor *color = AxsDropCustomDropletColor ?: [UIColor systemBlueColor];
        if (view) {
            objc_setAssociatedObject(view, AxsDropColorAssociationKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return color;
    }
    if (!AxsDropIconColorCache) {
        AxsDropIconColorCache = [[NSCache alloc] init];
        AxsDropIconColorCache.countLimit = 64;
    }
    NSString *sectionIdentifier = AxsDropSectionIdentifier(owner);
    if (sectionIdentifier) {
        UIColor *cachedColor = [AxsDropIconColorCache objectForKey:sectionIdentifier];
        if (cachedColor) {
            if (view) {
                objc_setAssociatedObject(view, AxsDropColorAssociationKey, cachedColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            return cachedColor;
        }
    }
    id content = AxsDropSafeValueForKey(AxsDropNotificationRequest(owner), @"content");
    UIImage *image = nil;
    id icons = AxsDropSafeValueForKey(content, @"icons");
    if ([icons isKindOfClass:[NSArray class]]) {
        for (id icon in icons) {
            if ([icon isKindOfClass:[UIImage class]] && [(UIImage *)icon CGImage]) {
                image = icon;
                break;
            }
        }
    }
    if (!image) {
        id icon = AxsDropSafeValueForKey(content, @"icon");
        if ([icon isKindOfClass:[UIImage class]] && [(UIImage *)icon CGImage]) {
            image = icon;
        }
    }
    if (!image && sectionIdentifier && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        @try {
            image = [UIImage _applicationIconImageForBundleIdentifier:sectionIdentifier format:2 scale:1.0];
        } @catch (NSException *exception) {
            image = nil;
        }
    }
    if (!image && view) {
        image = AxsDropIconImageFromViewTree(view);
    }
    if (!image) {
        return nil;
    }
    UIColor *color = AxsDropDominantColorFromImage(image);
    if (color) {
        if (sectionIdentifier) {
            [AxsDropIconColorCache setObject:color forKey:sectionIdentifier];
        }
        if (view) {
            objc_setAssociatedObject(view, AxsDropColorAssociationKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    return color;
}
