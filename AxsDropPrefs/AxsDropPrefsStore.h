#import <Foundation/Foundation.h>

static NSString *const AxsDropPrefsPath = @"/var/mobile/Library/Preferences/com.axs.drop.plist";

static NSDictionary *AxsDropLoadPrefs(void) {
    NSDictionary *prefs = AxsDropPrefsPath.length ? [NSDictionary dictionaryWithContentsOfFile:AxsDropPrefsPath] : nil;
    if (![prefs isKindOfClass:[NSDictionary class]]) {
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.axs.drop"];
        [defaults synchronize];
        prefs = [defaults persistentDomainForName:@"com.axs.drop"] ?: @{};
    }
    return prefs;
}

static BOOL AxsDropWritePref(NSString *key, id value, NSError **error) {
    if (!key.length || !AxsDropPrefsPath.length) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.axs.drop" code:1 userInfo:@{NSLocalizedDescriptionKey: @"配置文件路径或键名无效"}];
        }
        return NO;
    }
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSMutableDictionary *prefs;
    if (![fileManager fileExistsAtPath:AxsDropPrefsPath]) {
        prefs = [AxsDropLoadPrefs() mutableCopy];
    } else {
        NSData *data = [NSData dataWithContentsOfFile:AxsDropPrefsPath options:0 error:error];
        id object = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainers format:NULL error:error] : nil;
        if (![object isKindOfClass:[NSDictionary class]]) {
            if (error && !*error) {
                *error = [NSError errorWithDomain:@"com.axs.drop" code:2 userInfo:@{NSLocalizedDescriptionKey: @"配置文件格式不正确"}];
            }
            return NO;
        }
        prefs = [object mutableCopy];
    }
    if (value) {
        prefs[key] = value;
    } else {
        [prefs removeObjectForKey:key];
    }
    if (![fileManager createDirectoryAtPath:[AxsDropPrefsPath stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:error]) {
        return NO;
    }
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:prefs format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    if (!data || ![data writeToFile:AxsDropPrefsPath options:NSDataWritingAtomic error:error]) {
        return NO;
    }
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.axs.drop"];
    [defaults setPersistentDomain:prefs forName:@"com.axs.drop"];
    [defaults synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("com.axs.drop.preferences-changed"), NULL, NULL, true);
    return YES;
}
