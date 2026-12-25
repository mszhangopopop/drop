#import <Preferences/PSListController.h>
#import <UIKit/UIKit.h>

@interface AxsDropExcludedAppsListController : PSListController

@property (nonatomic, strong) NSMutableSet *axs_drop_excludedIDs;
@property (nonatomic, strong) NSArray *axs_drop_allApps;
@property (nonatomic, strong) NSArray *axs_drop_filteredApps;
@property (nonatomic, strong) UITextField *axs_drop_searchField;
@property (nonatomic, strong) UIView *axs_drop_searchHeader;

@end
