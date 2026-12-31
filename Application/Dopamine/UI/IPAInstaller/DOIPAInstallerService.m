//
//  DOIPAInstallerService.m
//  WeLoveJB
//

#import "DOIPAInstallerService.h"
#import "DOEnvironmentManager.h"
#import <libjailbreak/util.h>
#import <errno.h>
#import <spawn.h>
#import <sys/stat.h>
#import <sys/wait.h>
#import <fcntl.h>
#import <unistd.h>

extern char **environ;

static BOOL DOIsMachOAtPath(NSString *path) {
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)) return NO;
    int fd = open(path.fileSystemRepresentation, O_RDONLY);
    if (fd < 0) return NO;
    uint32_t magic = 0;
    ssize_t n = read(fd, &magic, sizeof(magic));
    close(fd);
    if (n != sizeof(magic)) return NO;
    return (magic == 0xfeedfacf || magic == 0xcffaedfe ||
            magic == 0xfeedface || magic == 0xcefaedfe ||
            magic == 0xcafebabe || magic == 0xbebafeca ||
            magic == 0xcafebabf || magic == 0xbfbafeca);
}

static int DORunCapture(NSString *execPath, NSArray<NSString *> *args, NSString **outText) {
    int pipefd[2] = {-1, -1};
    if (outText && pipe(pipefd) != 0) return -1;

    NSMutableArray<NSString *> *full = [NSMutableArray arrayWithObject:execPath];
    if (args) [full addObjectsFromArray:args];
    char **argv = calloc(full.count + 1, sizeof(char *));
    for (NSUInteger i = 0; i < full.count; i++) argv[i] = strdup(full[i].fileSystemRepresentation);

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    if (outText) {
        posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDOUT_FILENO);
        posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDERR_FILENO);
        posix_spawn_file_actions_addclose(&actions, pipefd[0]);
    }
    pid_t pid = 0;
    int rc = posix_spawn(&pid, execPath.fileSystemRepresentation, &actions, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    for (NSUInteger i = 0; i < full.count; i++) free(argv[i]);
    free(argv);

    if (rc != 0) {
        if (outText) { close(pipefd[0]); close(pipefd[1]); }
        return rc;
    }

    NSMutableData *data = [NSMutableData new];
    if (outText) {
        close(pipefd[1]);
        char buf[4096];
        ssize_t n;
        while ((n = read(pipefd[0], buf, sizeof(buf))) > 0) {
            [data appendBytes:buf length:(NSUInteger)n];
        }
        close(pipefd[0]);
    }

    int status = 0;
    while (waitpid(pid, &status, 0) == -1 && errno == EINTR) {}
    if (outText) *outText = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"";
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

@implementation DOIPAInstallerService

+ (void)installPackageAtPath:(NSString *)ipaPath
                         log:(void (^ _Nullable)(NSString *line))logBlock
                  completion:(void (^)(NSError * _Nullable error, NSString * _Nullable installedAppName))completion
{
    void (^emit)(NSString *) = ^(NSString *msg) {
        if (logBlock) {
            dispatch_async(dispatch_get_main_queue(), ^{ logBlock(msg); });
        }
    };

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        DOEnvironmentManager *env = [DOEnvironmentManager sharedManager];
        if (!env.isJailbroken) {
            NSError *err = [NSError errorWithDomain:@"WeLoveJBIPAInstaller" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Device is not jailbroken."}];
            dispatch_async(dispatch_get_main_queue(), ^{ completion(err, nil); });
            return;
        }

        NSString *helperPath = JBROOT_PATH(@"/Applications/WeLoveJBUtil.app/welovejbutil-helper");
        NSFileManager *fm = [NSFileManager defaultManager];

        __block int rc = -1;
        __block NSString *output = nil;
        __block NSString *installedApp = nil;

        if ([fm isExecutableFileAtPath:helperPath]) {
            emit(@"Using welovejbutil-helper (ldid resign + uicache, no CoreTrust)...");
            rc = DORunCapture(helperPath, @[@"install-ipa", ipaPath], &output);
            if (output.length > 0) emit(output);
            if (rc == 0) installedApp = ipaPath.lastPathComponent;
        } else {
            emit(@"Preparing direct jailbreak install (ldid + uicache, no CoreTrust)...");
            [env runAsRoot:^{
                [env runUnsandboxed:^{
                    NSString *ldid = JBROOT_PATH(@"/usr/bin/ldid");
                    NSString *unzip = JBROOT_PATH(@"/usr/bin/unzip");
                    NSString *uicache = JBROOT_PATH(@"/usr/bin/uicache");
                    if (![fm isExecutableFileAtPath:ldid] || ![fm isExecutableFileAtPath:uicache]) {
                        output = @"Missing ldid or uicache inside bootstrap.";
                        rc = 2;
                        return;
                    }

                    NSString *workDir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"wljb_ipa_%@", NSUUID.UUID.UUIDString]];
                    [fm createDirectoryAtPath:workDir withIntermediateDirectories:YES attributes:nil error:nil];

                    emit([NSString stringWithFormat:@"Extracting %@...", ipaPath.lastPathComponent]);
                    if ([fm isExecutableFileAtPath:unzip]) {
                        rc = DORunCapture(unzip, @[@"-q", @"-o", ipaPath, @"-d", workDir], &output);
                    } else {
                        rc = DORunCapture(JBROOT_PATH(@"/usr/bin/tar"), @[@"-xf", ipaPath, @"-C", workDir], &output);
                    }
                    if (rc != 0) {
                        [fm removeItemAtPath:workDir error:nil];
                        return;
                    }

                    NSString *payloadDir = [workDir stringByAppendingPathComponent:@"Payload"];
                    NSString *appName = nil;
                    for (NSString *entry in [fm contentsOfDirectoryAtPath:payloadDir error:nil]) {
                        if ([entry.pathExtension.lowercaseString isEqualToString:@"app"]) {
                            appName = entry;
                            break;
                        }
                    }
                    if (!appName) {
                        output = @"Archive does not contain Payload/*.app.";
                        rc = 3;
                        [fm removeItemAtPath:workDir error:nil];
                        return;
                    }

                    NSString *destDir = JBROOT_PATH(@"/Applications");
                    [fm createDirectoryAtPath:destDir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @(0755)} error:nil];
                    NSString *destApp = [destDir stringByAppendingPathComponent:appName];
                    if ([fm fileExistsAtPath:destApp]) {
                        DORunCapture(uicache, @[@"-u", destApp], NULL);
                        [fm removeItemAtPath:destApp error:nil];
                    }

                    NSError *moveErr = nil;
                    if (![fm moveItemAtPath:[payloadDir stringByAppendingPathComponent:appName] toPath:destApp error:&moveErr]) {
                        output = moveErr.localizedDescription ?: @"Failed moving app bundle.";
                        rc = 4;
                        [fm removeItemAtPath:workDir error:nil];
                        return;
                    }

                    [[NSData data] writeToFile:[destApp stringByAppendingPathComponent:@"_TrollStoreLite"] atomically:YES];

                    emit(@"Signing Mach-O binaries with ldid (preserving entitlements)...");
                    NSDirectoryEnumerator *en = [fm enumeratorAtPath:destApp];
                    NSString *rel = nil;
                    int count = 0;
                    while ((rel = [en nextObject])) {
                        NSString *full = [destApp stringByAppendingPathComponent:rel];
                        chown(full.fileSystemRepresentation, 0, 0);
                        if (DOIsMachOAtPath(full)) {
                            NSString *entOut = nil;
                            int er = DORunCapture(ldid, @[@"-e", full], &entOut);
                            if (er == 0 && [entOut containsString:@"<plist"]) {
                                NSString *entFile = [workDir stringByAppendingPathComponent:@"ent.plist"];
                                [entOut writeToFile:entFile atomically:YES encoding:NSUTF8StringEncoding error:nil];
                                DORunCapture(ldid, @[[@"-S" stringByAppendingString:entFile], full], NULL);
                                [fm removeItemAtPath:entFile error:nil];
                            } else {
                                DORunCapture(ldid, @[@"-S", full], NULL);
                            }
                            chmod(full.fileSystemRepresentation, 0755);
                            count++;
                        }
                    }
                    chown(destApp.fileSystemRepresentation, 0, 0);
                    chmod(destApp.fileSystemRepresentation, 0755);

                    emit([NSString stringWithFormat:@"Signed %d binary file(s). Updating icon cache...", count]);
                    DORunCapture(uicache, @[@"-p", destApp], &output);
                    [fm removeItemAtPath:workDir error:nil];
                    installedApp = appName;
                    rc = 0;
                }];
            }];
        }

        NSError *finalErr = nil;
        if (rc != 0) {
            finalErr = [NSError errorWithDomain:@"WeLoveJBIPAInstaller"
                                           code:rc
                                       userInfo:@{NSLocalizedDescriptionKey: (output.length > 0 ? output : [NSString stringWithFormat:@"Install failed with exit code %d", rc])}];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(finalErr, installedApp);
        });
    });
}

+ (NSArray<NSDictionary *> *)installedJailbreakApps
{
    DOEnvironmentManager *env = [DOEnvironmentManager sharedManager];
    if (!env.isJailbroken) return @[];

    NSMutableArray *result = [NSMutableArray new];
    NSString *appsDir = JBROOT_PATH(@"/Applications");
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *item in [fm contentsOfDirectoryAtPath:appsDir error:nil]) {
        if (![item.pathExtension.lowercaseString isEqualToString:@"app"]) continue;
        NSString *full = [appsDir stringByAppendingPathComponent:item];
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[full stringByAppendingPathComponent:@"Info.plist"]];
        NSString *bundleId = info[@"CFBundleIdentifier"] ?: item;
        NSString *name = info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] ?: [item stringByDeletingPathExtension];
        NSString *version = info[@"CFBundleShortVersionString"] ?: @"?";
        BOOL removable = ![bundleId isEqualToString:@"com.welovejb.util"] && ![bundleId isEqualToString:@"com.roothide.manager"];
        [result addObject:@{@"name": name, @"bundleId": bundleId, @"version": version, @"path": full, @"removable": @(removable)}];
    }
    return result;
}

+ (NSError * _Nullable)uninstallAppAtPath:(NSString *)appPath
{
    DOEnvironmentManager *env = [DOEnvironmentManager sharedManager];
    if (!env.isJailbroken) {
        return [NSError errorWithDomain:@"WeLoveJBIPAInstaller" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Device is not jailbroken."}];
    }

    NSString *appsDir = [JBROOT_PATH(@"/Applications") stringByStandardizingPath];
    NSString *std = [appPath stringByStandardizingPath];
    if (![std hasPrefix:appsDir] || ![std.pathExtension.lowercaseString isEqualToString:@"app"]) {
        return [NSError errorWithDomain:@"WeLoveJBIPAInstaller" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Invalid application path."}];
    }

    __block NSError *err = nil;
    [env runAsRoot:^{
        [env runUnsandboxed:^{
            DORunCapture(JBROOT_PATH(@"/usr/bin/uicache"), @[@"-u", std], NULL);
            [[NSFileManager defaultManager] removeItemAtPath:std error:&err];
        }];
    }];
    return err;
}

@end
