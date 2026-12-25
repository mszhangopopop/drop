#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import <UIKit/UIKit.h>

@protocol AxsDropSliderCellHandler <NSObject>

- (double)axs_drop_sliderValueForSpecifier:(PSSpecifier *)specifier;
- (void)axs_drop_setSliderValue:(double)value specifier:(PSSpecifier *)specifier;

@end

@interface AxsDropSliderCell : PSTableCell

@property (nonatomic, weak) id<AxsDropSliderCellHandler> handler;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UILabel *valueLabel;

- (void)axs_drop_reloadState;

@end
