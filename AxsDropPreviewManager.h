#import <UIKit/UIKit.h>

@interface AxsDropPreviewBannerWindow : UIWindow

@property (weak, nonatomic) UIView *interactiveCard;

@end

@interface AxsDropPreviewManager : NSObject

@property (strong, nonatomic) AxsDropPreviewBannerWindow *previewWindow;
@property (weak, nonatomic) UIView *previewCard;
@property (strong, nonatomic) UIColor *sampleColor;
@property (nonatomic) NSUInteger token;
@property (nonatomic) NSUInteger sampleIndex;
@property (nonatomic) BOOL dismissing;
@property (nonatomic) BOOL dragging;
@property (nonatomic) CGRect restingCardFrame;

+ (instancetype)shared;
- (UIWindowScene *)activeWindowScene;
- (void)teardownWindow;
- (void)handlePreviewPan:(UIPanGestureRecognizer *)gesture;
- (void)handleTap:(UITapGestureRecognizer *)gesture;
- (void)showPreview;
- (void)dismissPreviewFromSwipe:(BOOL)fromSwipe;

@end
