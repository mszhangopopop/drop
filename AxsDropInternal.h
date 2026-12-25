#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

@class AxsDropDropletAnimator;
@class AxsDropDropletEffectWindow;
@class AxsDropMotionTracker;

#import "AxsDropDropletAnimator.h"
#import "AxsDropMotionTracker.h"
#import "AxsDropMagneticNeckController.h"
#import "AxsDropPreviewManager.h"
#import "AxsDropConfig.h"

extern BOOL AxsDropEnabled;
extern BOOL AxsDropAnimateDismiss;
extern BOOL AxsDropBloomRimEnabled;
extern BOOL AxsDropIslandRecoilEnabled;
extern BOOL AxsDropMagneticSwipeNeckEnabled;
extern BOOL AxsDropGyroCurveEnabled;
extern BOOL AxsDropHapticsEnabled;
extern BOOL AxsDropPauseInLowPowerMode;
extern BOOL AxsDropPauseInLandscape;
extern BOOL AxsDropExcludedAppsEnabled;
extern NSInteger AxsDropPhysicsPreset;
extern NSInteger AxsDropDropletColorMode;
extern NSInteger AxsDropHapticStrength;
extern double AxsDropEntryDuration;
extern double AxsDropDropletAmplitude;
extern double AxsDropBloomRimWidth;
extern double AxsDropBloomRimDuration;
extern double AxsDropIslandRecoilIntensity;
extern double AxsDropMagneticNeckStrength;
extern double AxsDropGyroCurveIntensity;
extern UIColor *AxsDropCustomDropletColor;
extern NSSet *AxsDropExcludedBundleIDs;
extern AxsDropDropletAnimator *AxsDropCurrentAnimator;
extern CGRect AxsDropCachedCardRect;
extern double AxsDropCachedCardCornerRadius;
extern const void *AxsDropColorAssociationKey;
extern const void *AxsDropPanAssociationKey;
extern const void *AxsDropThrottleAssociationKey;

BOOL AxsDropShouldPause(void);
id AxsDropSafeValueForKey(id object, NSString *key);
BOOL AxsDropIsExcluded(id object);
UIView *AxsDropFindCardView(UIView *view, UIWindow *window);
UIView *AxsDropClimbContainer(UIView *view, UIWindow *window);
CGRect AxsDropCutoutRect(UIWindow *window);
UIColor *AxsDropDropletColorForOwner(id owner, UIView *view);
void AxsDropApplyPreferences(void);
UIImpactFeedbackGenerator *AxsDropMakeHapticGenerator(void);
