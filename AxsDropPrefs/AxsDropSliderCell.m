#import "AxsDropSliderCell.h"

#import <math.h>

@interface AxsDropSliderCell ()

- (void)axs_drop_updateLabel;
- (void)axs_drop_enterValue;
- (void)axs_drop_sliderMoved:(UISlider *)sender;
- (void)axs_drop_sliderCommitted:(UISlider *)sender;

@end

@implementation AxsDropSliderCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuseIdentifier specifier:specifier];
    if (self) {
        _slider = [[UISlider alloc] initWithFrame:CGRectZero];
        [_slider addTarget:self action:@selector(axs_drop_sliderMoved:) forControlEvents:UIControlEventValueChanged];
        [_slider addTarget:self action:@selector(axs_drop_sliderCommitted:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        [self.contentView addSubview:_slider];

        _valueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightRegular];
        _valueLabel.textColor = [UIColor secondaryLabelColor];
        _valueLabel.textAlignment = NSTextAlignmentRight;
        _valueLabel.adjustsFontSizeToFitWidth = YES;
        _valueLabel.minimumScaleFactor = 0.6;
        _valueLabel.userInteractionEnabled = YES;
        _valueLabel.accessibilityTraits = UIAccessibilityTraitButton;
        [_valueLabel addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(axs_drop_enterValue)]];
        [self.contentView addSubview:_valueLabel];

        self.textLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        [self axs_drop_reloadState];
    }
    return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    [self axs_drop_reloadState];
}

- (void)prepareForReuse {
    [super prepareForReuse];
    self.handler = nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.contentView.bounds);
    CGFloat height = CGRectGetHeight(self.contentView.bounds);
    CGFloat available = fmax(width - 32, 0);
    CGFloat valueWidth = fmin(available * 0.25, 52);
    CGFloat titleWidth = fmin(available * 0.32, 110);
    CGFloat sliderX = titleWidth + 16 + 8;
    CGFloat valueX = fmax(width - 16 - valueWidth, sliderX);
    self.textLabel.frame = CGRectMake(16, 0, titleWidth, height);
    CGFloat sliderY = fmax((height - 31) * 0.5, 0);
    _slider.frame = CGRectMake(sliderX, sliderY, fmax(valueX - 8 - sliderX, 0), 31);
    _valueLabel.frame = CGRectMake(valueX, 0, valueWidth, height);
}

- (void)axs_drop_reloadState {
    NSString *name = [self.specifier name] ?: @"";
    self.textLabel.text = name;
    _slider.accessibilityLabel = self.textLabel.text;
    double minimum = [[self.specifier propertyForKey:@"min"] doubleValue];
    double maximum = [[self.specifier propertyForKey:@"max"] doubleValue];
    if (!isfinite(minimum)) {
        minimum = 0;
    }
    if (maximum <= minimum || !isfinite(maximum)) {
        maximum = minimum + 1;
    }
    _slider.minimumValue = (float)minimum;
    _slider.maximumValue = (float)maximum;
    double value = self.handler ? [self.handler axs_drop_sliderValueForSpecifier:self.specifier]
                                : [[self.specifier propertyForKey:@"default"] doubleValue];
    if (!isfinite(value)) {
        value = minimum;
    }
    _slider.value = (float)fmax(minimum, fmin(maximum, value));
    [self axs_drop_updateLabel];
}

- (void)axs_drop_updateLabel {
    NSString *key = [self.specifier propertyForKey:@"key"];
    NSString *format = ([key isEqualToString:@"entryDuration"] || [key isEqualToString:@"bloomRimDuration"]) ? @"%.2f" : @"%.1f";
    NSString *text = [NSString stringWithFormat:format, (double)_slider.value];
    _valueLabel.text = text;
    _valueLabel.accessibilityLabel = [self.specifier name];
    _valueLabel.accessibilityValue = text;
    _slider.accessibilityValue = text;
}

- (void)axs_drop_enterValue {
    id handler = self.handler;
    if (![handler isKindOfClass:[UIViewController class]] || [handler presentedViewController]) {
        return;
    }
    double minimum = [[self.specifier propertyForKey:@"min"] doubleValue];
    double maximum = [[self.specifier propertyForKey:@"max"] doubleValue];
    if (!isfinite(minimum)) {
        minimum = 0;
    }
    if (maximum <= minimum || !isfinite(maximum)) {
        maximum = minimum + 1;
    }
    NSNumberFormatter *formatter = [[NSNumberFormatter alloc] init];
    formatter.locale = [NSLocale currentLocale];
    formatter.numberStyle = NSNumberFormatterDecimalStyle;
    formatter.usesGroupingSeparator = NO;
    formatter.maximumFractionDigits = 9;
    NSString *minimumText = [formatter stringFromNumber:@(minimum)];
    NSString *maximumText = [formatter stringFromNumber:@(maximum)];
    NSString *message = [NSString stringWithFormat:@"%@ - %@", minimumText, maximumText];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[self.specifier name] message:message preferredStyle:UIAlertControllerStyleAlert];
    __weak UIAlertController *weakAlert = alert;
    PSSpecifier *specifier = self.specifier;
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.keyboardType = minimum >= 0 ? UIKeyboardTypeDecimalPad : UIKeyboardTypeNumbersAndPunctuation;
        textField.text = [formatter stringFromNumber:@(self.slider.value)];
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *text = weakAlert.textFields.firstObject.text ?: @"";
        NSScanner *scanner = [NSScanner scannerWithString:text];
        scanner.locale = [NSLocale currentLocale];
        double value = 0;
        if ([scanner scanDouble:&value] && scanner.isAtEnd && isfinite(value)) {
            [handler axs_drop_setSliderValue:fmax(minimum, fmin(maximum, value)) specifier:specifier];
            if (self.specifier == specifier) {
                [self axs_drop_reloadState];
            }
        }
    }]];
    [handler presentViewController:alert animated:YES completion:nil];
}

- (void)axs_drop_sliderMoved:(UISlider *)sender {
    [self axs_drop_updateLabel];
    if (UIAccessibilityIsVoiceOverRunning()) {
        [self axs_drop_sliderCommitted:sender];
    }
}

- (void)axs_drop_sliderCommitted:(UISlider *)sender {
    [self axs_drop_updateLabel];
    [self.handler axs_drop_setSliderValue:(double)sender.value specifier:self.specifier];
}

@end
