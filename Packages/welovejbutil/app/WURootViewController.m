#import "WURootViewController.h"
#import "WUAppDelegate.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <errno.h>
#import <spawn.h>
#import <sys/utsname.h>
#import <sys/wait.h>
#import <unistd.h>

extern char **environ;

@interface WUAppsListViewController : UITableViewController
@property (nonatomic, strong) NSArray<NSDictionary *> *apps;
@property (nonatomic, copy) NSString *helperPath;
@end

@interface WURootViewController () <UIDocumentPickerDelegate>
@property (nonatomic, strong) NSDictionary *systemInfo;
@property (nonatomic, strong) NSArray<NSArray<NSDictionary *> *> *sections;
@property (nonatomic, strong) NSArray<NSString *> *sectionTitles;
@end

@implementation WURootViewController

- (NSString *)helperPath {
    return [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"welovejbutil-helper"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"welovejbutil";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    [self buildModel];
    [self refreshSystemInfo];
}

- (void)buildModel {
    // Modeled directly on the reference layout:
    // 1. PACKAGE MANAGERS (Zebra, Sileo, Cydia)
    // 2. ADDITIONAL SOFTWARE (NewTerm 3 Beta, Santander)
    // 3. APP INSTALLER (IPA / TIPA without CoreTrust)
    // 4. QUICK ACTIONS (UICache, Respring, Safe Mode, Userspace Reboot, Full Reboot, Kernel Panic, Link Bootstrap, Unlink Bootstrap, Remove Jailbreak)
    // 5. SYSTEM INFO (Bootstrap: Procursus (WeLoveJB) + info button)
    self.sectionTitles = @[
        @"PACKAGE MANAGERS",
        @"ADDITIONAL SOFTWARE",
        @"APP INSTALLER",
        @"QUICK ACTIONS",
        @"SYSTEM INFO",
    ];

    self.sections = @[
        @[
            @{@"id": @"pm_zebra", @"title": @"Zebra", @"image": @"zebra.png", @"symbol": @"shippingbox.fill", @"color": [UIColor blackColor]},
            @{@"id": @"pm_sileo", @"title": @"Sileo", @"image": @"sileo.png", @"symbol": @"cube.box.fill", @"color": [UIColor systemTealColor]},
            @{@"id": @"pm_cydia", @"title": @"Cydia", @"symbol": @"archivebox.fill", @"color": [UIColor colorWithRed:0.48 green:0.32 blue:0.20 alpha:1.0]},
        ],
        @[
            @{@"id": @"add_newterm", @"title": @"NewTerm 3 Beta", @"symbol": @"terminal.fill", @"color": [UIColor blackColor]},
            @{@"id": @"add_santander", @"title": @"Santander", @"symbol": @"folder.fill", @"color": [UIColor systemIndigoColor]},
        ],
        @[
            @{@"id": @"ipa_install", @"title": @"Install IPA / TIPA", @"symbol": @"plus.app.fill", @"color": [UIColor systemBlueColor]},
            @{@"id": @"ipa_manage", @"title": @"Installed Jailbreak Apps", @"symbol": @"square.grid.2x2.fill", @"color": [UIColor systemPurpleColor]},
        ],
        @[
            @{@"id": @"act_uicache", @"title": @"UICache", @"symbol": @"square", @"color": [UIColor systemBlueColor]},
            @{@"id": @"act_respring", @"title": @"Respring", @"symbol": @"arrow.clockwise", @"color": [UIColor systemBlueColor]},
            @{@"id": @"act_safemode", @"title": @"Safe Mode", @"symbol": @"exclamationmark.triangle.fill", @"color": [UIColor systemOrangeColor]},
            @{@"id": @"act_userspace", @"title": @"Userspace Reboot", @"symbol": @"arrowtriangle.left.square.fill", @"color": [UIColor systemOrangeColor]},
            @{@"id": @"act_reboot", @"title": @"Full Reboot", @"symbol": @"arrowtriangle.left.fill", @"color": [UIColor systemRedColor]},
            @{@"id": @"act_panic", @"title": @"Kernel Panic", @"symbol": @"exclamationmark.triangle.fill", @"color": [UIColor systemRedColor]},
            @{@"id": @"act_link", @"title": @"Link Bootstrap", @"symbol": @"link", @"color": [UIColor systemBlueColor]},
            @{@"id": @"act_unlink", @"title": @"Unlink Bootstrap", @"symbol": @"xmark.square", @"color": [UIColor systemRedColor]},
            @{@"id": @"act_remove", @"title": @"Remove Jailbreak", @"symbol": @"trash.fill", @"color": [UIColor systemRedColor]},
        ],
        @[
            @{@"id": @"sys_info", @"title": @"Bootstrap: Procursus (WeLoveJB)", @"info": @YES},
        ],
    ];
}

- (int)runHelperWithArgs:(NSArray<NSString *> *)args output:(NSString **)outputOut {
    NSString *helper = [self helperPath];
    int pipefd[2] = {-1, -1};
    if (pipe(pipefd) != 0) return -1;

    NSMutableArray<NSString *> *full = [NSMutableArray arrayWithObject:helper];
    if (args) [full addObjectsFromArray:args];
    char **argv = calloc(full.count + 1, sizeof(char *));
    for (NSUInteger i = 0; i < full.count; i++) {
        argv[i] = strdup(full[i].fileSystemRepresentation);
    }

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDOUT_FILENO);
    posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDERR_FILENO);
    posix_spawn_file_actions_addclose(&actions, pipefd[0]);

    pid_t pid = 0;
    int rc = posix_spawn(&pid, helper.fileSystemRepresentation, &actions, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    for (NSUInteger i = 0; i < full.count; i++) free(argv[i]);
    free(argv);

    if (rc != 0) {
        close(pipefd[0]);
        close(pipefd[1]);
        if (outputOut) *outputOut = [NSString stringWithFormat:@"Failed to launch helper (errno %d)", rc];
        return rc;
    }

    close(pipefd[1]);
    NSMutableData *buf = [NSMutableData new];
    char chunk[4096];
    ssize_t n;
    while ((n = read(pipefd[0], chunk, sizeof(chunk))) > 0) {
        [buf appendBytes:chunk length:(NSUInteger)n];
    }
    close(pipefd[0]);

    int status = 0;
    while (waitpid(pid, &status, 0) == -1 && errno == EINTR) {}
    if (outputOut) *outputOut = [[NSString alloc] initWithData:buf encoding:NSUTF8StringEncoding] ?: @"";
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    return -1;
}

- (void)refreshSystemInfo {
    // Compute system info in-process without spawning the setuid helper on launch.
    NSString *jbroot = [WUAppDelegate detectedJBRoot];
    BOOL isRH = [[jbroot lastPathComponent] hasPrefix:@".jbroot-"];
    struct utsname u;
    uname(&u);
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    NSString *iosStr = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion];
    NSMutableArray *pms = [NSMutableArray new];
    NSString *appsDir = [jbroot stringByAppendingPathComponent:@"Applications"];
    for (NSString *item in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:appsDir error:nil]) {
        NSString *lower = item.lowercaseString;
        if ([lower isEqualToString:@"sileo.app"]) [pms addObject:@"Sileo"];
        else if ([lower isEqualToString:@"zebra.app"]) [pms addObject:@"Zebra"];
        else if ([lower isEqualToString:@"cydia.app"]) [pms addObject:@"Cydia"];
    }
    self.systemInfo = @{
        @"bootstrap": @"Procursus (WeLoveJB)",
        @"mode": isRH ? @"RootHide" : @"Rootless",
        @"jbroot": jbroot ?: @"",
        @"ios": iosStr,
        @"arch": [NSString stringWithUTF8String:u.machine ?: "unknown"],
        @"installedPMs": pms,
    };
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    });
}

- (void)runActionWithTitle:(NSString *)title args:(NSArray<NSString *> *)args {
    UIAlertController *busy = [UIAlertController alertControllerWithTitle:title message:@"Working..." preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:busy animated:YES completion:^{
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NSString *out = nil;
            int rc = [self runHelperWithArgs:args output:&out];
            dispatch_async(dispatch_get_main_queue(), ^{
                [busy dismissViewControllerAnimated:YES completion:^{
                    NSString *trimmed = [out stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    if (trimmed.length > 700) {
                        trimmed = [trimmed substringFromIndex:trimmed.length - 700];
                    }
                    NSString *msg = trimmed.length > 0 ? trimmed : (rc == 0 ? @"Completed successfully." : [NSString stringWithFormat:@"Finished with exit code %d.", rc]);
                    [self showAlertWithTitle:(rc == 0 ? title : [NSString stringWithFormat:@"%@ (Exit %d)", title, rc]) message:msg];
                }];
            });
        });
    }];
}

- (void)confirmActionWithTitle:(NSString *)title message:(NSString *)message confirmTitle:(NSString *)confirmTitle destructive:(BOOL)destructive handler:(void (^)(void))handler {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:confirmTitle style:(destructive ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault) handler:^(UIAlertAction * _Nonnull action) {
        if (handler) handler();
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)installPackageViaApt:(NSString *)pkg displayName:(NSString *)displayName {
    [self runActionWithTitle:[NSString stringWithFormat:@"Install %@", displayName] args:@[@"apt-install", pkg]];
}

- (void)downloadAndInstallDebFromURL:(NSString *)urlString displayName:(NSString *)displayName fallbackAptPkg:(NSString *)aptPkg {
    UIAlertController *busy = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Installing %@", displayName] message:@"Downloading package..." preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:busy animated:YES completion:^{
        NSURL *url = [NSURL URLWithString:urlString];
        NSURLSessionDownloadTask *task = [[NSURLSession sharedSession] downloadTaskWithURL:url completionHandler:^(NSURL * _Nullable location, NSURLResponse * _Nullable response, NSError * _Nullable error) {
            NSInteger status = ((NSHTTPURLResponse *)response).statusCode;
            if (!error && location && status >= 200 && status < 300) {
                NSString *tmpDeb = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"wljb_%@.deb", NSUUID.UUID.UUIDString]];
                [[NSFileManager defaultManager] removeItemAtPath:tmpDeb error:nil];
                [[NSFileManager defaultManager] copyItemAtPath:location.path toPath:tmpDeb error:nil];
                NSString *out = nil;
                int rc = [self runHelperWithArgs:@[@"install-deb", tmpDeb] output:&out];
                [[NSFileManager defaultManager] removeItemAtPath:tmpDeb error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [busy dismissViewControllerAnimated:YES completion:^{
                        [self showAlertWithTitle:displayName message:(out.length > 0 ? out : (rc == 0 ? @"Installed successfully." : @"Install failed."))];
                    }];
                });
                return;
            }
            if (aptPkg.length > 0) {
                NSString *out = nil;
                int rc = [self runHelperWithArgs:@[@"apt-install", aptPkg] output:&out];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [busy dismissViewControllerAnimated:YES completion:^{
                        [self showAlertWithTitle:displayName message:(out.length > 0 ? out : (rc == 0 ? @"Installed via apt." : @"Could not install package. Check network and APT repos."))];
                    }];
                });
            } else {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [busy dismissViewControllerAnimated:YES completion:^{
                        [self showAlertWithTitle:displayName message:(error.localizedDescription ?: @"Download failed.")];
                    }];
                });
            }
        }];
        [task resume];
    }];
}

- (void)openDocumentPicker {
    NSMutableArray<UTType *> *types = [NSMutableArray arrayWithObject:UTTypeData];
    UTType *ipaType = [UTType typeWithFilenameExtension:@"ipa"];
    if (ipaType) [types addObject:ipaType];
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    [self installIPAFromURL:url];
}

- (void)installIPAFromURL:(NSURL *)url {
    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:url.lastPathComponent ?: @"app.ipa"];
    [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
    NSError *err = nil;
    if (![[NSFileManager defaultManager] copyItemAtPath:url.path toPath:tmpPath error:&err]) {
        if (scoped) [url stopAccessingSecurityScopedResource];
        [self showAlertWithTitle:@"Install IPA / TIPA" message:(err.localizedDescription ?: @"Unable to read selected file.")];
        return;
    }
    if (scoped) [url stopAccessingSecurityScopedResource];

    UIAlertController *busy = [UIAlertController alertControllerWithTitle:@"Installing IPA / TIPA" message:@"Signing with ldid (no CoreTrust) and running uicache..." preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:busy animated:YES completion:^{
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NSString *out = nil;
            int rc = [self runHelperWithArgs:@[@"install-ipa", tmpPath] output:&out];
            [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                [busy dismissViewControllerAnimated:YES completion:^{
                    [self showAlertWithTitle:(rc == 0 ? @"Installed" : @"Install Failed") message:(out.length > 0 ? out : (rc == 0 ? @"Done." : [NSString stringWithFormat:@"Exit code %d", rc]))];
                }];
            });
        });
    }];
}

- (void)openInstalledAppsManager {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *out = nil;
        NSArray *apps = @[];
        if ([self runHelperWithArgs:@[@"list-apps"] output:&out] == 0 && out.length > 0) {
            id parsed = [NSJSONSerialization JSONObjectWithData:[out dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
            if ([parsed isKindOfClass:[NSArray class]]) apps = parsed;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            WUAppsListViewController *vc = [[WUAppsListViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
            vc.apps = apps;
            vc.helperPath = [self helperPath];
            [self.navigationController pushViewController:vc animated:YES];
        });
    });
}

#pragma mark - Table Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sections[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sectionTitles[section];
}

- (UIImage *)badgeIconWithSymbol:(NSString *)symbolName backgroundColor:(UIColor *)bgColor {
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:7.0];
        [bgColor setFill];
        [path fill];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold];
        UIImage *img = [[UIImage systemImageNamed:symbolName withConfiguration:cfg] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        CGSize imgSize = img.size;
        [img drawInRect:CGRectMake((size.width - imgSize.width) / 2.0, (size.height - imgSize.height) / 2.0, imgSize.width, imgSize.height)];
    }];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item = self.sections[indexPath.section][indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"wu_cell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"wu_cell"];
    }
    cell.textLabel.text = item[@"title"];

    if ([item[@"info"] boolValue]) {
        cell.imageView.image = nil;
        UIButton *infoBtn = [UIButton buttonWithType:UIButtonTypeInfoLight];
        infoBtn.userInteractionEnabled = NO;
        cell.accessoryView = infoBtn;
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    NSString *imgFile = item[@"image"];
    UIImage *loaded = nil;
    if (imgFile.length > 0) {
        NSString *p = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:imgFile];
        UIImage *raw = [UIImage imageWithContentsOfFile:p];
        if (raw) {
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(30, 30)];
            loaded = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 30, 30) cornerRadius:7.0] addClip];
                [raw drawInRect:CGRectMake(0, 0, 30, 30)];
            }];
        }
    }
    cell.imageView.image = loaded ?: [self badgeIconWithSymbol:item[@"symbol"] backgroundColor:item[@"color"]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *ident = self.sections[indexPath.section][indexPath.row][@"id"];

    if ([ident isEqualToString:@"pm_zebra"]) {
        [self installPackageViaApt:@"xyz.willy.zebra" displayName:@"Zebra"];
    } else if ([ident isEqualToString:@"pm_sileo"]) {
        [self installPackageViaApt:@"org.coolstar.sileo" displayName:@"Sileo"];
    } else if ([ident isEqualToString:@"pm_cydia"]) {
        [self confirmActionWithTitle:@"Cydia"
                             message:@"Cydia is deprecated on iOS 15–18 Rootless/RootHide and may not work properly. Sileo or Zebra are recommended. Try installing via APT anyway?"
                        confirmTitle:@"Try Install"
                         destructive:NO
                             handler:^{
            [self installPackageViaApt:@"cydia" displayName:@"Cydia"];
        }];
    } else if ([ident isEqualToString:@"add_newterm"]) {
        [self installPackageViaApt:@"ws.hbang.newterm3" displayName:@"NewTerm 3 Beta"];
    } else if ([ident isEqualToString:@"add_santander"]) {
        [self downloadAndInstallDebFromURL:@"https://github.com/SerenaKit/Santander/releases/latest/download/com.serena.santander_iphoneos-arm64.deb"
                               displayName:@"Santander"
                            fallbackAptPkg:@"com.serena.santander"];
    } else if ([ident isEqualToString:@"ipa_install"]) {
        [self openDocumentPicker];
    } else if ([ident isEqualToString:@"ipa_manage"]) {
        [self openInstalledAppsManager];
    } else if ([ident isEqualToString:@"act_uicache"]) {
        [self runActionWithTitle:@"UICache" args:@[@"uicache"]];
    } else if ([ident isEqualToString:@"act_respring"]) {
        [self runHelperWithArgs:@[@"respring"] output:NULL];
    } else if ([ident isEqualToString:@"act_safemode"]) {
        [self confirmActionWithTitle:@"Safe Mode"
                             message:@"Restart SpringBoard into Safe Mode (tweak injection disabled)?"
                        confirmTitle:@"Enter Safe Mode"
                         destructive:NO
                             handler:^{
            [self runHelperWithArgs:@[@"safemode"] output:NULL];
        }];
    } else if ([ident isEqualToString:@"act_userspace"]) {
        [self confirmActionWithTitle:@"Userspace Reboot"
                             message:@"Restart userspace now?"
                        confirmTitle:@"Reboot Userspace"
                         destructive:NO
                             handler:^{
            [self runHelperWithArgs:@[@"userspace-reboot"] output:NULL];
        }];
    } else if ([ident isEqualToString:@"act_reboot"]) {
        [self confirmActionWithTitle:@"Full Reboot"
                             message:@"Reboot the device completely? You will need to re-run WeLoveJB afterwards."
                        confirmTitle:@"Reboot"
                         destructive:YES
                             handler:^{
            [self runHelperWithArgs:@[@"reboot"] output:NULL];
        }];
    } else if ([ident isEqualToString:@"act_panic"]) {
        [self confirmActionWithTitle:@"Kernel Panic"
                             message:@"Warning: this will immediately force a kernel panic and reboot your device."
                        confirmTitle:@"Trigger Panic"
                         destructive:YES
                             handler:^{
            [self runHelperWithArgs:@[@"kernel-panic"] output:NULL];
        }];
    } else if ([ident isEqualToString:@"act_link"]) {
        [self runActionWithTitle:@"Link Bootstrap" args:@[@"link-bootstrap"]];
    } else if ([ident isEqualToString:@"act_unlink"]) {
        [self confirmActionWithTitle:@"Unlink Bootstrap"
                             message:@"Unlink /var/jb (Rootless) and unregister jailbreak apps from icon cache?"
                        confirmTitle:@"Unlink"
                         destructive:YES
                             handler:^{
            [self runActionWithTitle:@"Unlink Bootstrap" args:@[@"unlink-bootstrap"]];
        }];
    } else if ([ident isEqualToString:@"act_remove"]) {
        [self confirmActionWithTitle:@"Remove Jailbreak"
                             message:@"This deletes all WeLoveJB bootstrap files (RootHide and/or Rootless) and reboots the device. This cannot be undone."
                        confirmTitle:@"Remove Jailbreak"
                         destructive:YES
                             handler:^{
            [self runActionWithTitle:@"Remove Jailbreak" args:@[@"remove-jailbreak"]];
        }];
    } else if ([ident isEqualToString:@"sys_info"]) {
        NSDictionary *info = self.systemInfo;
        NSString *pms = [(NSArray *)info[@"installedPMs"] componentsJoinedByString:@", "] ?: @"None";
        NSString *msg = [NSString stringWithFormat:@"Bootstrap: Procursus (WeLoveJB)\nMode: %@\niOS: %@\nArch: %@\njbroot: %@\nPackage Managers: %@",
                         info[@"mode"] ?: @"Unknown",
                         info[@"ios"] ?: @"?",
                         info[@"arch"] ?: @"?",
                         info[@"jbroot"] ?: [WUAppDelegate detectedJBRoot],
                         pms.length > 0 ? pms : @"None"];
        [self showAlertWithTitle:@"System Info" message:msg];
    }
}

@end

@implementation WUAppsListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Installed Apps";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return MAX(1, (NSInteger)self.apps.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"app_cell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"app_cell"];
    if (self.apps.count == 0) {
        cell.textLabel.text = @"No jailbreak apps found.";
        cell.detailTextLabel.text = nil;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *app = self.apps[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@ (%@)", app[@"name"], app[@"version"]];
    cell.detailTextLabel.text = app[@"bundleId"];
    cell.selectionStyle = [app[@"removable"] boolValue] ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.apps.count == 0) return;
    NSDictionary *app = self.apps[indexPath.row];
    if (![app[@"removable"] boolValue]) return;

    NSString *appPath = app[@"path"];
    NSString *appName = app[@"name"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Uninstall %@?", appName]
                                                                   message:app[@"bundleId"]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Uninstall" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            char *argv[] = {(char *)self.helperPath.fileSystemRepresentation, "uninstall-app", (char *)appPath.fileSystemRepresentation, NULL};
            pid_t pid = 0;
            int rc = posix_spawn(&pid, argv[0], NULL, NULL, argv, environ);
            int status = 0;
            if (rc == 0) {
                while (waitpid(pid, &status, 0) == -1 && errno == EINTR) {}
            }
            BOOL ok = (rc == 0 && WIFEXITED(status) && WEXITSTATUS(status) == 0);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (ok && indexPath.row < (NSInteger)self.apps.count) {
                    NSMutableArray *m = self.apps.mutableCopy;
                    [m removeObjectAtIndex:indexPath.row];
                    self.apps = m;
                    [tableView reloadData];
                } else if (!ok) {
                    UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:@"Uninstall Failed"
                                                                                      message:[NSString stringWithFormat:@"Could not uninstall %@ (rc=%d).", appName, rc]
                                                                               preferredStyle:UIAlertControllerStyleAlert];
                    [errAlert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                    [self presentViewController:errAlert animated:YES completion:nil];
                }
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
