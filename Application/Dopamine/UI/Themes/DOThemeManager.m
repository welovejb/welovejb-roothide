//
//  DOThemeManager.m
//  Dopamine
//
//  Created by tomt000 on 14/02/2024.
//

#import "DOThemeManager.h"
#import "DOPreferenceManager.h"
#import "TetChecker.h"
#import "DOEnvironmentManager.h"
#import <libjailbreak/util.h>
#import <sys/stat.h>
#import <unistd.h>

NSString * const DOAutoThemeSelectionKey = @"auto";

static NSString * const DOThemePreferenceKey = @"theme";
static NSString * const DOManualThemePreferenceKey = @"manualThemeSelection";

@implementation DOThemeManager

+ (instancetype)sharedInstance
{
    static DOThemeManager *sharedManager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedManager = [[DOThemeManager alloc] init];
    });
    return sharedManager;
}

- (id)init
{
    self = [super init];
    if (self) {
        self.themes = [[NSMutableArray alloc] init];
        
        NSString *path = [[NSBundle mainBundle] pathForResource:@"Themes" ofType:@"plist"];
        NSArray *themes = [NSArray arrayWithContentsOfFile:path];

        for (NSDictionary *theme in themes) {
            DOTheme *newTheme = [[DOTheme alloc] initWithDictionary:theme];
            [((NSMutableArray *)self.themes) addObject:newTheme];
        }

    }
    return self;
}

- (NSArray*)getAvailableThemeKeys
{
    NSMutableArray *keys = [[NSMutableArray alloc] init];
    for (DOTheme *theme in _themes) {
        [keys addObject:theme.key];
    }
    return keys;
}

- (NSArray*)getAvailableThemeNames
{
    NSMutableArray *names = [[NSMutableArray alloc] init];
    for (DOTheme *theme in _themes) {
        [names addObject:theme.name];
    }
    return names;
}

- (DOTheme*)getThemeForKey:(NSString*)key
{
    for (DOTheme *theme in _themes) {
        if ([theme.key isEqualToString:key]) {
            return theme;
        }
    }
    return nil;
}

- (DOTheme*)enabledTheme
{
    if (![self isManualThemeSelection]) {
        [self updateThemeAutomatically];
    }

    id value = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOThemePreferenceKey];
    if (!value)
        return self.themes.firstObject;
    return [self getThemeForKey:value] ?: self.themes.firstObject;
}

- (BOOL)isManualThemeSelection
{
    id manualValue = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOManualThemePreferenceKey];
    if (manualValue) {
        return [manualValue boolValue];
    }

    // Legacy compatibility: custom themes (anything other than the automatic
    // seasonal keys) could only be stored by a manual selection in Settings.
    NSString *storedTheme = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOThemePreferenceKey];
    if (storedTheme) {
        return ![storedTheme isEqualToString:@"default"]
            && ![storedTheme isEqualToString:@"christmas"]
            && ![storedTheme isEqualToString:@"tet"];
    }
    return NO;
}

- (void)setManualThemeSelection:(BOOL)isManual
{
    [[DOPreferenceManager sharedManager] setPreferenceValue:@(isManual) forKey:DOManualThemePreferenceKey];
}

- (NSString *)themeSelectionKey
{
    if (![self isManualThemeSelection]) {
        return DOAutoThemeSelectionKey;
    }

    NSString *storedTheme = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOThemePreferenceKey];
    return storedTheme ?: DOAutoThemeSelectionKey;
}

- (void)selectThemeKey:(NSString *)key
{
    if (!key || [key isEqualToString:DOAutoThemeSelectionKey]) {
        [self setManualThemeSelection:NO];
        [self updateThemeAutomatically];
        [self syncThemeToSharedStorage];
        return;
    }

    if (![self getThemeForKey:key]) {
        return;
    }

    [[DOPreferenceManager sharedManager] setPreferenceValue:key forKey:DOThemePreferenceKey];
    [self setManualThemeSelection:YES];
    [self syncThemeToSharedStorage];
}

- (void)syncThemeToSharedStorage
{
    NSString *themeKey = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOThemePreferenceKey] ?: @"default";
    DOTheme *theme = [self getThemeForKey:themeKey] ?: self.themes.firstObject;
    NSDictionary *payload = @{
        @"themeKey": theme.key ?: @"default",
        @"selectionKey": [self themeSelectionKey] ?: DOAutoThemeSelectionKey,
        @"icon": theme.icon ?: @"",
        @"updatedAt": @([[NSDate date] timeIntervalSince1970]),
    };

    NSString *localPath = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/com.welovejb.theme.plist"];
    [payload writeToFile:localPath atomically:YES];

    DOEnvironmentManager *env = [DOEnvironmentManager sharedManager];
    if (env.isJailbroken) {
        NSString *sharedPath = JBROOT_PATH(@"/var/mobile/Library/Preferences/com.welovejb.theme.plist");
        if (sharedPath.length > 0) {
            [env runAsRoot:^{
                [env runUnsandboxed:^{
                    NSString *dir = [sharedPath stringByDeletingLastPathComponent];
                    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{
                        NSFilePosixPermissions: @(0755),
                        NSFileOwnerAccountID: @(501),
                        NSFileGroupOwnerAccountID: @(501),
                    } error:nil];
                    [payload writeToFile:sharedPath atomically:YES];
                    chown(sharedPath.fileSystemRepresentation, 501, 501);
                    chmod(sharedPath.fileSystemRepresentation, 0644);
                }];
            }];
        }
    }
}

- (void)applyAppIconForTheme:(DOTheme *)theme completion:(void (^ _Nullable)(NSError * _Nullable error))completion
{
    void (^runOnMain)(void) = ^{
        UIApplication *app = [UIApplication sharedApplication];
        if (!app.supportsAlternateIcons) {
            if (completion) completion(nil);
            return;
        }

        NSString *targetIcon = theme.icon;
        if (targetIcon.length == 0 || [theme.key isEqualToString:@"default"]) {
            targetIcon = nil;
        }

        NSString *currentIcon = app.alternateIconName;
        BOOL matches = (currentIcon == nil && targetIcon == nil) || (currentIcon != nil && targetIcon != nil && [currentIcon isEqualToString:targetIcon]);
        if (matches) {
            if (completion) completion(nil);
            return;
        }

        [app setAlternateIconName:targetIcon completionHandler:^(NSError * _Nullable error) {
            if (error) {
                NSLog(@"WeLoveJB: Error changing app icon to %@: %@", targetIcon ?: @"default", error);
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(error);
            });
        }];
    };

    if ([NSThread isMainThread]) {
        runOnMain();
    } else {
        dispatch_async(dispatch_get_main_queue(), runOnMain);
    }
}

+ (NSString *)automaticThemeKeyForDate:(NSDate *)date
{
    if (!date) {
        date = [NSDate date];
    }

    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    NSTimeZone *tz = [NSTimeZone timeZoneWithName:@"Asia/Ho_Chi_Minh"];
    if (!tz) {
        tz = [NSTimeZone timeZoneForSecondsFromGMT:7 * 60 * 60];
    }
    [calendar setTimeZone:tz];
    NSDateComponents *components = [calendar components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:date];

    // Christmas: Dec 15 - Dec 31. Checked first, so Christmas has priority.
    if (components.month == 12 && components.day >= 15) {
        return @"christmas";
    }

    // Tet: lunar 25/12 through lunar 5/1 (inclusive, Asia/Ho_Chi_Minh)
    if ([TetChecker dateIsInTet:date]) {
        return @"tet";
    }

    return @"default";
}

+ (NSDictionary<NSString *, id> *)nextThemeTransitionAfterDate:(NSDate *)date
{
    if (!date) {
        date = [NSDate date];
    }

    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    NSTimeZone *tz = [NSTimeZone timeZoneWithName:@"Asia/Ho_Chi_Minh"];
    if (!tz) {
        tz = [NSTimeZone timeZoneForSecondsFromGMT:7 * 60 * 60];
    }
    [calendar setTimeZone:tz];

    NSString *currentKey = [self automaticThemeKeyForDate:date];
    for (NSInteger offset = 1; offset <= 400; offset++) {
        NSDate *candidateDate = [calendar dateByAddingUnit:NSCalendarUnitDay value:offset toDate:date options:0];
        if (!candidateDate) {
            break;
        }
        NSString *candidateKey = [self automaticThemeKeyForDate:candidateDate];
        if (![candidateKey isEqualToString:currentKey]) {
            return @{@"date": candidateDate, @"themeKey": candidateKey};
        }
    }
    return nil;
}

- (void)updateThemeAutomatically
{
    NSString *newThemeKey = [DOThemeManager automaticThemeKeyForDate:[NSDate date]];

    NSString *currentTheme = [[DOPreferenceManager sharedManager] preferenceValueForKey:DOThemePreferenceKey];
    if (![currentTheme isEqualToString:newThemeKey]) {
        [[DOPreferenceManager sharedManager] setPreferenceValue:newThemeKey forKey:DOThemePreferenceKey];
        [self syncThemeToSharedStorage];
    }
}


+ (UIColor*)menuColorWithAlpha:(float)alpha
{
    DOTheme *theme = [[DOThemeManager sharedInstance] enabledTheme];
    
    UIColor *color = theme.actionMenuColor;
    CGFloat red, green, blue, currentAlpha;
    [color getRed:&red green:&green blue:&blue alpha:&currentAlpha];
    return [UIColor colorWithRed:red green:green blue:blue alpha:currentAlpha * alpha];
}


@end
