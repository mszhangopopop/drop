#import "AxsDropConfig.h"

static NSString *const AxsDropConfigPath = @"/var/mobile/Library/Preferences/com.axs.drop.plist";

static void AxsDropConfigDarwinCallback(CFNotificationCenterRef center, void *observer, CFNotificationName name, const void *object, CFDictionaryRef userInfo) {
    AxsDropConfig *config = (__bridge AxsDropConfig *)observer;
    dispatch_async(config.reloadQueue, ^{
        [config axs_drop_reload];
    });
}

@implementation AxsDropConfig

+ (instancetype)axs_drop_shared {
    static AxsDropConfig *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _reloadQueue = dispatch_queue_create("com.axs.drop.preferences", NULL);
        [self axs_drop_reload];
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self, AxsDropConfigDarwinCallback, CFSTR("com.axs.drop.preferences-changed"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        dispatch_async(_reloadQueue, ^{
            [self axs_drop_reload];
        });
    }
    return self;
}

- (void)axs_drop_reload {
    NSDictionary *prefs = AxsDropConfigPath.length ? [NSDictionary dictionaryWithContentsOfFile:AxsDropConfigPath] : nil;
    if (![prefs isKindOfClass:[NSDictionary class]]) {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.axs.drop"];
        [defaults synchronize];
        prefs = [defaults persistentDomainForName:@"com.axs.drop"] ?: @{};
    }
    self.snapshot = prefs;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:@"com.axs.drop.preferences-changed" object:self];
    });
}

- (id)axs_drop_valueForKey:(NSString *)key defaultValue:(id)defaultValue {
    return self.snapshot[key] ?: defaultValue;
}

- (NSDictionary *)axs_drop_snapshot {
    return self.snapshot ?: @{};
}

- (BOOL)axs_drop_isEnabled {
    id value = [self axs_drop_valueForKey:@"enabled" defaultValue:(id)kCFBooleanFalse];
    if (![value isKindOfClass:[NSNumber class]]) {
        return NO;
    }
    return [value boolValue];
}

- (void)dealloc {
    CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self);
}

@end
