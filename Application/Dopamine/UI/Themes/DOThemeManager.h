//
//  DOThemeManager.h
//  Dopamine
//
//  Created by tomt000 on 14/02/2024.
//

#import <Foundation/Foundation.h>
#import "DOTheme.h"

NS_ASSUME_NONNULL_BEGIN

// Selection key used by the Settings theme picker to enable automatic seasonal themes.
extern NSString * const DOAutoThemeSelectionKey;

@interface DOThemeManager : NSObject

@property (nonatomic, retain) NSArray<DOTheme*> *themes;

+ (instancetype)sharedInstance;

+ (UIColor*)menuColorWithAlpha:(float)alpha;

// Returns the automatic seasonal theme key for a date, calculated in Asia/Ho_Chi_Minh:
// "christmas" (Dec 15-31, checked first), "tet" (lunar 25/12 through lunar 5/1), or "default".
+ (NSString *)automaticThemeKeyForDate:(NSDate *)date;

// Returns the next automatic theme change after the given date:
// @{@"date": NSDate, @"themeKey": NSString}. Uses Asia/Ho_Chi_Minh and no network.
// Returns nil if no change is found in the next 400 days.
+ (nullable NSDictionary<NSString *, id> *)nextThemeTransitionAfterDate:(NSDate *)date;

- (NSArray*)getAvailableThemeKeys;
- (NSArray*)getAvailableThemeNames;
- (DOTheme*)getThemeForKey:(NSString*)key;
- (DOTheme*)enabledTheme;

- (BOOL)isManualThemeSelection;
- (void)setManualThemeSelection:(BOOL)isManual;
- (void)updateThemeAutomatically;

// Applies a selection from Settings. Pass DOAutoThemeSelectionKey to resume automatic
// seasonal selection, or a theme key from Themes.plist to keep that theme.
- (void)selectThemeKey:(NSString *)key;

// Returns DOAutoThemeSelectionKey while automatic selection is active, otherwise the stored theme key.
- (NSString *)themeSelectionKey;

// Syncs active theme metadata so companion apps (e.g. WeLoveJBUtil) mirror the active icon.
- (void)syncThemeToSharedStorage;

// Immediately applies the alternate app icon for the given theme (nil for primary/default)
// and invokes completion on the main queue once iOS finishes updating the icon.
- (void)applyAppIconForTheme:(DOTheme *)theme completion:(void (^ _Nullable)(NSError * _Nullable error))completion;

@end

NS_ASSUME_NONNULL_END
