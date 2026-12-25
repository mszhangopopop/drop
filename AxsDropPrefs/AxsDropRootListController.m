#import "AxsDropRootListController.h"

#import "AxsDropPrefsStore.h"
#import <Preferences/PSSpecifier.h>
#import <math.h>

@interface AxsDropRootListController ()

- (void)axs_drop_reloadSummary:(NSNotification *)notification;
- (void)axs_drop_addButton:(NSString *)title action:(SEL)action to:(NSMutableArray *)specifiers;
- (void)axs_drop_showColorFormatError;
- (void)axs_drop_openURL:(NSURL *)url fallback:(NSURL *)fallback;
- (void)axs_drop_openRepository:(PSSpecifier *)specifier;
- (void)axs_drop_openTelegram:(PSSpecifier *)specifier;

@end

@implementation AxsDropRootListController

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(axs_drop_reloadSummary:) name:@"AxsDrop.excluded-apps-changed" object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self name:@"AxsDrop.excluded-apps-changed" object:nil];
}

- (void)axs_drop_reloadSummary:(NSNotification *)notification {
    [self reloadSpecifierID:@"excludedAppsLink" animated:NO];
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [[self loadSpecifiersFromPlistName:@"AxsDropRoot" target:self] mutableCopy];
        PSSpecifier *group = [PSSpecifier preferenceSpecifierNamed:@"关于我们" target:self set:nil get:nil detail:nil cell:PSGroupCell edit:nil];
        [_specifiers addObject:group];
        [self axs_drop_addButton:@"Sileo 越狱源" action:@selector(axs_drop_openRepository:) to:_specifiers];
        [self axs_drop_addButton:@"TG分享频道" action:@selector(axs_drop_openTelegram:) to:_specifiers];
    }
    return _specifiers;
}

- (void)axs_drop_addButton:(NSString *)title action:(SEL)action to:(NSMutableArray *)specifiers {
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:title target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
    [specifier setButtonAction:action];
    [specifiers addObject:specifier];
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key.length) {
        return nil;
    }
    id value = AxsDropLoadPrefs()[key];
    return value ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key.length) {
        return;
    }
    NSError *error = nil;
    if (!AxsDropWritePref(key, value, &error)) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"设置未保存" message:error.localizedDescription ?: @"请检查配置文件路径和写入权限。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        [self reloadSpecifiers];
        return;
    }
    if ([key isEqualToString:@"physicsPreset"]) {
        NSInteger preset = [value integerValue];
        if ((NSUInteger)preset < 3) {
            double entryDuration = preset == 0 ? 0.34 : preset == 1 ? 0.48 : 0.58;
            double dropletAmplitude = preset == 0 ? 0.75 : preset == 1 ? 1.0 : 1.38;
            AxsDropWritePref(@"entryDuration", @(entryDuration), NULL);
            AxsDropWritePref(@"dropletAmplitude", @(dropletAmplitude), NULL);
            [self reloadSpecifierID:@"entryDuration" animated:YES];
            [self reloadSpecifierID:@"dropletAmplitude" animated:YES];
        }
    } else if ([key isEqualToString:@"entryDuration"] || [key isEqualToString:@"dropletAmplitude"]) {
        id preset = AxsDropLoadPrefs()[@"physicsPreset"];
        if (!preset || [preset integerValue] != 3) {
            AxsDropWritePref(@"physicsPreset", @3, NULL);
            [self reloadSpecifierID:@"physicsPreset" animated:NO];
        }
    }
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([PSListController instancesRespondToSelector:_cmd]) {
        [super tableView:tableView willDisplayCell:cell forRowAtIndexPath:indexPath];
    }
    if ([cell isKindOfClass:[AxsDropSliderCell class]]) {
        AxsDropSliderCell *sliderCell = (AxsDropSliderCell *)cell;
        sliderCell.handler = self;
        [sliderCell axs_drop_reloadState];
    }
}

- (double)axs_drop_sliderValueForSpecifier:(PSSpecifier *)specifier {
    id value = [self readPreferenceValue:specifier];
    return [value isKindOfClass:[NSNumber class]] ? [value doubleValue] : 0.0;
}

- (void)axs_drop_setSliderValue:(double)value specifier:(PSSpecifier *)specifier {
    double minimum = [[specifier propertyForKey:@"min"] doubleValue];
    double maximum = [[specifier propertyForKey:@"max"] doubleValue];
    if (!isfinite(minimum)) {
        minimum = 0;
    }
    if (maximum <= minimum || !isfinite(maximum)) {
        maximum = minimum + 1;
    }
    if (!isfinite(value)) {
        value = minimum;
    }
    [self setPreferenceValue:@(fmax(minimum, fmin(maximum, value))) specifier:specifier];
}

- (NSString *)axs_drop_excludedAppsSummary:(PSSpecifier *)specifier {
    id value = AxsDropLoadPrefs()[@"excludedBundleIDs"];
    if (![value isKindOfClass:[NSArray class]] || [value count] == 0) {
        return @"无";
    }
    if ([value count] == 1) {
        return @"1 个应用";
    }
    return [NSString stringWithFormat:@"%lu 个应用", (unsigned long)[value count]];
}

- (void)axs_drop_triggerTestPreview:(PSSpecifier *)specifier {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("com.axs.drop.test-preview"), NULL, NULL, true);
}

- (void)axs_drop_openCustomColorPicker:(PSSpecifier *)specifier {
    id current = AxsDropLoadPrefs()[@"customDropletColorHex"];
    NSString *currentHex = [current isKindOfClass:[NSString class]] ? current : @"#0A84FF";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"自定义水滴颜色" message:@"输入十六进制颜色值，例如 #0A84FF" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.text = currentHex;
        textField.placeholder = @"#0A84FF";
        textField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *text = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([text hasPrefix:@"#"]) {
            text = [text substringFromIndex:1];
        }
        NSCharacterSet *hexCharacters = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEFabcdef"];
        if (text.length == 6 && [hexCharacters isSupersetOfSet:[NSCharacterSet characterSetWithCharactersInString:text]]) {
            AxsDropWritePref(@"customDropletColorHex", [@"#" stringByAppendingString:[text uppercaseString]], NULL);
            AxsDropWritePref(@"dropletColorMode", @2, NULL);
            [self reloadSpecifierID:@"dropletColorMode" animated:NO];
        } else {
            [self axs_drop_showColorFormatError];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)axs_drop_showColorFormatError {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"颜色格式不正确" message:@"请输入 6 位十六进制颜色值，例如 #0A84FF。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)axs_drop_resetToDefaults:(PSSpecifier *)specifier {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重置灵动水滴" message:@"确定要将所有开关、滑条、颜色及排除应用恢复为默认值吗？" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"恢复默认" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        NSArray *keys = @[@"enabled", @"animateDismiss", @"physicsPreset", @"entryDuration", @"dropletAmplitude", @"dropletColorMode", @"customDropletColorHex", @"bloomRimEnabled", @"bloomRimWidth", @"bloomRimDuration", @"islandRecoilEnabled", @"islandRecoilIntensity", @"magneticSwipeNeckEnabled", @"magneticNeckStrength", @"gyroCurveEnabled", @"gyroCurveIntensity", @"hapticsEnabled", @"hapticStrength", @"pauseInLowPowerMode", @"pauseInLandscape", @"excludedAppsEnabled", @"excludedBundleIDs"];
        for (NSString *key in keys) {
            AxsDropWritePref(key, nil, NULL);
        }
        [self reloadSpecifiers];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)axs_drop_openURL:(NSURL *)url fallback:(NSURL *)fallback {
    if (!url) {
        return;
    }
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:^(BOOL success) {
        if (success) {
            return;
        }
        if (!fallback) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"无法打开链接" message:@"请确认已安装对应应用。" preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        } else {
            [self axs_drop_openURL:fallback fallback:nil];
        }
    }];
}

- (void)axs_drop_openRepository:(PSSpecifier *)specifier {
    NSString *encoded = [@"https://iosdumpzzz.github.io/iosdump.repo" stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSURL *primary = [NSURL URLWithString:[@"sileo://source/" stringByAppendingString:encoded ?: @"https://iosdumpzzz.github.io/iosdump.repo"]];
    NSURL *fallback = [NSURL URLWithString:@"https://iosdumpzzz.github.io/iosdump.repo"];
    [self axs_drop_openURL:primary fallback:fallback];
}

- (void)axs_drop_openTelegram:(PSSpecifier *)specifier {
    [self axs_drop_openURL:[NSURL URLWithString:@"tg://resolve?domain=iosdumpzzz"] fallback:[NSURL URLWithString:@"https://t.me/iosdumpzzz"]];
}


@end
