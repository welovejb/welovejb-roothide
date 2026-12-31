//
//  DOIPAInstallerService.h
//  WeLoveJB
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface DOIPAInstallerService : NSObject

+ (void)installPackageAtPath:(NSString *)ipaPath
                         log:(void (^ _Nullable)(NSString *line))logBlock
                  completion:(void (^)(NSError * _Nullable error, NSString * _Nullable installedAppName))completion;

+ (NSArray<NSDictionary *> *)installedJailbreakApps;

+ (NSError * _Nullable)uninstallAppAtPath:(NSString *)appPath;

@end

NS_ASSUME_NONNULL_END
