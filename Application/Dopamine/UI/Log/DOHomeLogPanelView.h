//
//  DOHomeLogPanelView.h
//  WeLoveJB
//

#import <UIKit/UIKit.h>
#import "DOLogViewProtocol.h"

NS_ASSUME_NONNULL_BEGIN

@interface DOHomeLogPanelView : UIView <DOLogViewProtocol>

- (instancetype)initWithThemeKey:(NSString *)themeKey;
- (void)clearLogs;

@end

NS_ASSUME_NONNULL_END
