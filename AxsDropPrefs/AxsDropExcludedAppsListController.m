#import "AxsDropExcludedAppsListController.h"

#import "AxsDropPrefsStore.h"
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>

@interface NSObject (AxsDropAppWorkspace)

+ (id)defaultWorkspace;
- (NSArray *)allInstalledApplications;
- (NSArray *)allApplications;
- (NSString *)applicationIdentifier;
- (NSString *)bundleIdentifier;
- (NSString *)applicationType;
- (NSArray *)appTags;
- (NSString *)localizedName;
- (void)axs_drop_setExcluded:(BOOL)excluded forSpecifier:(PSSpecifier *)specifier;

@end

@interface UIImage (AxsDropAppIcon)

+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(NSInteger)format scale:(CGFloat)scale;

@end

@interface AxsDropAppEntry : NSObject

@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;

@end

@implementation AxsDropAppEntry
@end

@interface AxsDropExcludedAppCell : PSTableCell

- (void)axs_drop_applySpecifier:(PSSpecifier *)specifier;
- (void)axs_drop_toggleChanged:(UISwitch *)sender;

@end

@implementation AxsDropExcludedAppCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuseIdentifier specifier:specifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
        self.detailTextLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        self.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        self.imageView.layer.cornerRadius = 7;
        self.imageView.clipsToBounds = YES;
        UISwitch *toggle = [[UISwitch alloc] init];
        [toggle addTarget:self action:@selector(axs_drop_toggleChanged:) forControlEvents:UIControlEventValueChanged];
        self.accessoryView = toggle;
        [self axs_drop_applySpecifier:specifier];
    }
    return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    [self axs_drop_applySpecifier:specifier];
}

- (void)axs_drop_applySpecifier:(PSSpecifier *)specifier {
    NSString *bundleID = [specifier propertyForKey:@"bundleID"];
    NSString *label = [specifier propertyForKey:@"label"];
    self.textLabel.text = label ?: bundleID;
    self.detailTextLabel.text = bundleID;
    [(UISwitch *)self.accessoryView setOn:[[specifier propertyForKey:@"excluded"] boolValue]];
    UIImage *icon = nil;
    if ([UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        @try {
            icon = [UIImage _applicationIconImageForBundleIdentifier:bundleID format:0 scale:[UIScreen mainScreen].scale];
        } @catch (NSException *exception) {
            icon = nil;
        }
    }
    if (!icon) {
        icon = [UIImage systemImageNamed:@"app.fill"];
    }
    self.imageView.image = icon;
}

- (void)axs_drop_toggleChanged:(UISwitch *)sender {
    [[self.specifier target] axs_drop_setExcluded:sender.isOn forSpecifier:self.specifier];
}

@end

@interface AxsDropExcludedAppsListController ()

- (void)axs_drop_rebuildSpecifiers;
- (void)axs_drop_loadInstalledApps;
- (void)axs_drop_applyFilter;
- (void)axs_drop_searchChanged:(UITextField *)sender;
- (void)axs_drop_saveExcludedIDs;
- (void)axs_drop_setExcluded:(BOOL)excluded forSpecifier:(PSSpecifier *)specifier;
- (void)axs_drop_addManualBundleID;

@end

@implementation AxsDropExcludedAppsListController

- (instancetype)init {
    self = [super init];
    if (self) {
        self.title = @"排除的应用";
        _axs_drop_excludedIDs = [NSMutableSet set];
        id value = AxsDropLoadPrefs()[@"excludedBundleIDs"];
        if ([value isKindOfClass:[NSArray class]]) {
            for (id bundleID in value) {
                if ([bundleID isKindOfClass:[NSString class]] && [bundleID length] > 0) {
                    [_axs_drop_excludedIDs addObject:bundleID];
                }
            }
        }
        _axs_drop_allApps = @[];
        _axs_drop_filteredApps = @[];
        [self axs_drop_loadInstalledApps];
    }
    return self;
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [NSMutableArray array];
        [self axs_drop_rebuildSpecifiers];
    }
    return _specifiers;
}

- (void)axs_drop_rebuildSpecifiers {
    if (!self.navigationItem.rightBarButtonItem) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(axs_drop_addManualBundleID)];
    }
    NSMutableArray *specifiers = [NSMutableArray array];
    PSSpecifier *group = [PSSpecifier preferenceSpecifierNamed:nil target:self set:nil get:nil detail:nil cell:PSGroupCell edit:nil];
    [specifiers addObject:group];
    for (AxsDropAppEntry *entry in _axs_drop_filteredApps) {
        PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:entry.displayName target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
        [specifier setProperty:@"AxsDropExcludedAppCell" forKey:@"cellClass"];
        [specifier setProperty:entry.bundleID forKey:@"bundleID"];
        [specifier setProperty:entry.displayName forKey:@"label"];
        [specifier setProperty:@([_axs_drop_excludedIDs containsObject:entry.bundleID]) forKey:@"excluded"];
        [specifiers addObject:specifier];
    }
    _specifiers = specifiers;
    [self reloadSpecifiers];
}

- (void)axs_drop_loadInstalledApps {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableDictionary *entries = [NSMutableDictionary dictionary];
        NSArray *apps = nil;
        Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        if ([workspaceClass respondsToSelector:@selector(defaultWorkspace)]) {
            id workspace = [workspaceClass defaultWorkspace];
            if (workspace && [workspace respondsToSelector:@selector(allInstalledApplications)]) {
                apps = [workspace allInstalledApplications];
            } else if (workspace && [workspace respondsToSelector:@selector(allApplications)]) {
                apps = [workspace allApplications];
            }
        }
        for (id app in apps) {
            NSString *bundleID = nil;
            if ([app respondsToSelector:@selector(applicationIdentifier)]) {
                bundleID = [app applicationIdentifier];
            }
            if (!bundleID.length && [app respondsToSelector:@selector(bundleIdentifier)]) {
                bundleID = [app bundleIdentifier];
            }
            if (!bundleID.length) {
                continue;
            }
            NSString *type = [app respondsToSelector:@selector(applicationType)] ? [app applicationType] : nil;
            id tags = [app respondsToSelector:@selector(appTags)] ? [app appTags] : nil;
            BOOL hidden = [tags isKindOfClass:[NSArray class]] && [tags containsObject:@"hidden"];
            BOOL isUser = [type isEqualToString:@"User"];
            BOOL isSystemVisible = [type isEqualToString:@"System"] && !hidden && ![bundleID hasPrefix:@"com.apple.Internal"];
            if (!(isUser || isSystemVisible) && ![self.axs_drop_excludedIDs containsObject:bundleID]) {
                continue;
            }
            NSString *name = [app respondsToSelector:@selector(localizedName)] ? [app localizedName] : nil;
            if (!name.length) {
                name = bundleID;
            }
            AxsDropAppEntry *entry = [[AxsDropAppEntry alloc] init];
            entry.bundleID = bundleID;
            entry.displayName = name;
            entries[bundleID] = entry;
        }
        for (NSString *bundleID in self.axs_drop_excludedIDs) {
            if (!entries[bundleID]) {
                AxsDropAppEntry *entry = [[AxsDropAppEntry alloc] init];
                entry.bundleID = bundleID;
                entry.displayName = bundleID;
                entries[bundleID] = entry;
            }
        }
        NSArray *sorted = [entries.allValues sortedArrayUsingComparator:^NSComparisonResult(AxsDropAppEntry *first, AxsDropAppEntry *second) {
            BOOL firstExcluded = [self.axs_drop_excludedIDs containsObject:first.bundleID];
            BOOL secondExcluded = [self.axs_drop_excludedIDs containsObject:second.bundleID];
            if (firstExcluded != secondExcluded) {
                return firstExcluded ? NSOrderedAscending : NSOrderedDescending;
            }
            return [first.displayName localizedCaseInsensitiveCompare:second.displayName];
        }];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.axs_drop_allApps = sorted;
            [self axs_drop_applyFilter];
        });
    });
}

- (void)axs_drop_applyFilter {
    NSString *query = [self.axs_drop_searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!query.length) {
        self.axs_drop_filteredApps = _axs_drop_allApps ?: @[];
    } else {
        NSMutableArray *filtered = [NSMutableArray array];
        for (AxsDropAppEntry *entry in _axs_drop_allApps) {
            if ([entry.displayName localizedCaseInsensitiveContainsString:query] || [entry.bundleID localizedCaseInsensitiveContainsString:query]) {
                [filtered addObject:entry];
            }
        }
        self.axs_drop_filteredApps = filtered;
    }
    [self axs_drop_rebuildSpecifiers];
}

- (UITextField *)axs_drop_searchField {
    if (!_axs_drop_searchField) {
        UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 36)];
        header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        header.backgroundColor = [UIColor systemGroupedBackgroundColor];
        UITextField *field = [[UITextField alloc] initWithFrame:CGRectMake(16, 4, 288, 28)];
        field.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        field.borderStyle = UITextBorderStyleRoundedRect;
        field.placeholder = @"搜索应用名称或标识符";
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        [field addTarget:self action:@selector(axs_drop_searchChanged:) forControlEvents:UIControlEventEditingChanged];
        [header addSubview:field];
        _axs_drop_searchField = field;
        _axs_drop_searchHeader = header;
    }
    return _axs_drop_searchField;
}

- (void)axs_drop_searchChanged:(UITextField *)sender {
    [self axs_drop_applyFilter];
}

- (void)axs_drop_saveExcludedIDs {
    NSArray *sorted = [_axs_drop_excludedIDs.allObjects sortedArrayUsingSelector:@selector(compare:)];
    NSError *error = nil;
    if (AxsDropWritePref(@"excludedBundleIDs", sorted, &error)) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"AxsDrop.excluded-apps-changed" object:self];
    } else {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"设置未保存" message:error.localizedDescription ?: @"请检查配置文件路径和写入权限。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)axs_drop_setExcluded:(BOOL)excluded forSpecifier:(PSSpecifier *)specifier {
    NSString *bundleID = [specifier propertyForKey:@"bundleID"];
    if (!bundleID.length) {
        return;
    }
    if (excluded) {
        [_axs_drop_excludedIDs addObject:bundleID];
    } else {
        [_axs_drop_excludedIDs removeObject:bundleID];
    }
    [specifier setProperty:@(excluded) forKey:@"excluded"];
    [self axs_drop_saveExcludedIDs];
}

- (void)axs_drop_addManualBundleID {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"添加排除的应用标识符" message:@"输入应用标识符（例如 com.apple.Maps），该应用将始终使用系统原生横幅动画。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = @"例如 com.apple.Maps";
        textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"排除" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *bundleID = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (bundleID.length > 0) {
            [self.axs_drop_excludedIDs addObject:bundleID];
            [self axs_drop_saveExcludedIDs];
            [self axs_drop_loadInstalledApps];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        [self axs_drop_searchField];
        return _axs_drop_searchHeader;
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        return 36.0;
    }
    return [super tableView:tableView heightForHeaderInSection:section];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"打开某个应用的开关即可跳过灵动水滴，保留系统原生通知动画。点击右上角「+」可手动添加应用标识符。";
}

@end
