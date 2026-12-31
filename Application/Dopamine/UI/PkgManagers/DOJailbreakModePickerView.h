//
//  DOJailbreakModePickerView.h
//  WeLoveJB
//

#import <UIKit/UIKit.h>
#import "DOEnvironmentManager.h"

NS_ASSUME_NONNULL_BEGIN

@interface DOJailbreakModePickerView : UIView

- (instancetype)initWithCallback:(void (^)(DOJailbreakMode mode))callback;

@end

NS_ASSUME_NONNULL_END
