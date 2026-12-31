#import <UIKit/UIKit.h>

@interface WUAppDelegate : UIResponder <UIApplicationDelegate>

@property (nonatomic, strong) UIWindow *window;

+ (NSString *)detectedJBRoot;
+ (void)syncThemeIconIfNeeded;

@end
