#import "WUAppDelegate.h"
#import "WURootViewController.h"

@implementation WUAppDelegate

+ (NSString *)detectedJBRoot {
    NSString *bundlePath = [[NSBundle mainBundle].bundlePath stringByResolvingSymlinksInPath];
    // <jbroot>/Applications/WeLoveJBUtil.app -> 2 levels up
    NSString *candidate = [[bundlePath stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
    if (candidate.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:[candidate stringByAppendingPathComponent:@"usr/bin"]]) {
        return candidate;
    }
    if ([[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/usr/bin"]) {
        return @"/var/jb";
    }
    return @"/var/jb";
}

+ (NSString *)fallbackSeasonalIconForDate:(NSDate *)date {
    NSCalendar *greg = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    NSTimeZone *tz = [NSTimeZone timeZoneWithName:@"Asia/Ho_Chi_Minh"] ?: [NSTimeZone timeZoneForSecondsFromGMT:7 * 3600];
    greg.timeZone = tz;
    NSDateComponents *c = [greg components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:date];
    if (c.month == 12 && c.day >= 15) {
        return @"AppIcon_Christmas";
    }
    int key = (int)c.year * 10000 + (int)c.month * 100 + (int)c.day;
    static const int tetRanges[][3] = {
        {2023, 20230116, 20230126},
        {2024, 20240204, 20240214},
        {2025, 20250124, 20250202},
        {2026, 20260212, 20260221},
        {2027, 20270201, 20270210},
        {2028, 20280121, 20280130},
        {2029, 20290208, 20290217},
        {2030, 20300128, 20300206},
    };
    for (size_t i = 0; i < sizeof(tetRanges) / sizeof(tetRanges[0]); i++) {
        if ((int)c.year == tetRanges[i][0] && key >= tetRanges[i][1] && key <= tetRanges[i][2]) {
            return @"AppIcon_Tet";
        }
    }
    return nil;
}

+ (void)syncThemeIconIfNeeded {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app.supportsAlternateIcons) return;

    NSString *jbroot = [self detectedJBRoot];
    NSString *themePlistPath = [jbroot stringByAppendingPathComponent:@"var/mobile/Library/Preferences/com.welovejb.theme.plist"];
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:themePlistPath];
    NSString *targetIcon = nil;

    if (prefs) {
        NSString *themeKey = prefs[@"themeKey"];
        if ([themeKey isEqualToString:@"christmas"]) {
            targetIcon = @"AppIcon_Christmas";
        } else if ([themeKey isEqualToString:@"tet"]) {
            targetIcon = @"AppIcon_Tet";
        } else {
            targetIcon = nil;
        }
    } else {
        targetIcon = [self fallbackSeasonalIconForDate:[NSDate date]];
    }

    NSString *currentIcon = app.alternateIconName;
    BOOL same = (currentIcon == nil && targetIcon == nil) || (currentIcon != nil && targetIcon != nil && [currentIcon isEqualToString:targetIcon]);
    if (!same) {
        [app setAlternateIconName:targetIcon completionHandler:^(NSError * _Nullable error) {
            if (error) {
                NSLog(@"WeLoveJBUtil icon sync error: %@", error);
            }
        }];
    }
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    WURootViewController *rootVC = [[WURootViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:rootVC];
    nav.navigationBar.prefersLargeTitles = YES;
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];

    [WUAppDelegate syncThemeIconIfNeeded];
    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    [WUAppDelegate syncThemeIconIfNeeded];
}

- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options {
    NSString *ext = url.pathExtension.lowercaseString;
    if ([ext isEqualToString:@"ipa"] || [ext isEqualToString:@"tipa"]) {
        UINavigationController *nav = (UINavigationController *)self.window.rootViewController;
        WURootViewController *root = (WURootViewController *)nav.viewControllers.firstObject;
        if ([root isKindOfClass:[WURootViewController class]]) {
            [root installIPAFromURL:url];
            return YES;
        }
    }
    return NO;
}

@end
