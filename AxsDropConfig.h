#import <Foundation/Foundation.h>

@interface AxsDropConfig : NSObject

@property (copy) NSDictionary *snapshot;
@property (strong, nonatomic) dispatch_queue_t reloadQueue;

+ (instancetype)axs_drop_shared;
- (void)axs_drop_reload;
- (id)axs_drop_valueForKey:(NSString *)key defaultValue:(id)defaultValue;
- (NSDictionary *)axs_drop_snapshot;
- (BOOL)axs_drop_isEnabled;

@end
