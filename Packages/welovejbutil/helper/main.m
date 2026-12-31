#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <spawn.h>
#import <sys/stat.h>
#import <sys/utsname.h>
#import <sys/wait.h>
#import <errno.h>
#import <dlfcn.h>
#import <signal.h>
#import <unistd.h>
#import <fcntl.h>

extern char **environ;
typedef int (*reboot3_fn)(uint64_t flags, ...);

static int WUCallReboot(uint64_t flags) {
    reboot3_fn fn = (reboot3_fn)dlsym(RTLD_DEFAULT, "reboot3");
    if (fn) {
        return fn(flags, 0);
    }
    return -1;
}

static NSString *WUDetectJBRoot(void) {
    NSString *envRoot = [[[NSProcessInfo processInfo] environment] objectForKey:@"WLJB_ROOT"];
    if (envRoot.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:envRoot]) {
        return envRoot;
    }

    uint32_t size = PATH_MAX;
    char execPath[PATH_MAX] = {0};
    if (_NSGetExecutablePath(execPath, &size) == 0) {
        NSString *resolved = [[NSString stringWithUTF8String:execPath] stringByResolvingSymlinksInPath];
        // <jbroot>/Applications/WeLoveJBUtil.app/welovejbutil-helper -> 3 levels up
        NSString *candidate = [[[resolved stringByDeletingLastPathComponent] stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
        if (candidate.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:[candidate stringByAppendingPathComponent:@"usr/bin"]]) {
            return candidate;
        }
    }

    if ([[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/usr/bin"]) {
        return @"/var/jb";
    }

    NSString *bundleApps = @"/var/containers/Bundle/Application";
    for (NSString *entry in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:bundleApps error:nil]) {
        if ([entry hasPrefix:@".jbroot-"] && entry.length == 24) {
            return [bundleApps stringByAppendingPathComponent:entry];
        }
    }
    return @"/var/jb";
}

static BOOL WUIsRootHideRoot(NSString *jbroot) {
    return [[jbroot lastPathComponent] hasPrefix:@".jbroot-"];
}

static NSString *WUJBPath(NSString *jbroot, NSString *rel) {
    if (!rel || rel.length == 0) return jbroot;
    if ([rel hasPrefix:@"/"]) {
        return [jbroot stringByAppendingPathComponent:[rel substringFromIndex:1]];
    }
    return [jbroot stringByAppendingPathComponent:rel];
}

static int WURunCmd(NSString *execPath, NSArray<NSString *> *args, NSString **outputOut) {
    int pipefd[2] = {-1, -1};
    if (outputOut) {
        if (pipe(pipefd) != 0) return -1;
    }

    NSMutableArray<NSString *> *fullArgs = [NSMutableArray arrayWithObject:execPath];
    if (args) [fullArgs addObjectsFromArray:args];
    char **argv = calloc(fullArgs.count + 1, sizeof(char *));
    for (NSUInteger i = 0; i < fullArgs.count; i++) {
        argv[i] = strdup(fullArgs[i].fileSystemRepresentation);
    }

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    if (outputOut) {
        posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDOUT_FILENO);
        posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDERR_FILENO);
        posix_spawn_file_actions_addclose(&actions, pipefd[0]);
    }

    pid_t pid = 0;
    int rc = posix_spawn(&pid, execPath.fileSystemRepresentation, &actions, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    for (NSUInteger i = 0; i < fullArgs.count; i++) free(argv[i]);
    free(argv);

    if (rc != 0) {
        if (outputOut) {
            close(pipefd[0]);
            close(pipefd[1]);
            *outputOut = [NSString stringWithFormat:@"Failed to spawn %@ (errno %d)", execPath, rc];
        }
        return rc;
    }

    NSMutableData *buf = [NSMutableData new];
    if (outputOut) {
        close(pipefd[1]);
        char chunk[4096];
        ssize_t n;
        while ((n = read(pipefd[0], chunk, sizeof(chunk))) > 0) {
            [buf appendBytes:chunk length:(NSUInteger)n];
        }
        close(pipefd[0]);
    }

    int status = 0;
    while (waitpid(pid, &status, 0) == -1 && errno == EINTR) {}

    if (outputOut) {
        *outputOut = [[NSString alloc] initWithData:buf encoding:NSUTF8StringEncoding] ?: @"";
    }
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    return -1;
}

static BOOL WUIsMachOFile(NSString *path) {
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)) {
        return NO;
    }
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

static int WUSignMachOAdHoc(NSString *ldidPath, NSString *binaryPath) {
    NSString *entPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"wljb_ent_%@.plist", NSUUID.UUID.UUIDString]];
    NSString *entOut = nil;
    int er = WURunCmd(ldidPath, @[@"-e", binaryPath], &entOut);
    BOOL hasValidEnt = (er == 0 && entOut.length > 0 && [entOut containsString:@"<plist"]);
    int rc = 0;
    if (hasValidEnt) {
        [entOut writeToFile:entPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        NSString *signArg = [@"-S" stringByAppendingString:entPath];
        rc = WURunCmd(ldidPath, @[signArg, binaryPath], NULL);
        [[NSFileManager defaultManager] removeItemAtPath:entPath error:nil];
    } else {
        rc = WURunCmd(ldidPath, @[@"-S", binaryPath], NULL);
    }
    chmod(binaryPath.fileSystemRepresentation, 0755);
    return rc;
}

static int WUInstallIPAPackage(NSString *jbroot, NSString *ipaPath) {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:ipaPath]) {
        fprintf(stderr, "File not found: %s\n", ipaPath.UTF8String);
        return 1;
    }

    NSString *ldidPath = WUJBPath(jbroot, @"/usr/bin/ldid");
    NSString *unzipPath = WUJBPath(jbroot, @"/usr/bin/unzip");
    NSString *uicachePath = WUJBPath(jbroot, @"/usr/bin/uicache");
    if (![fm isExecutableFileAtPath:ldidPath]) {
        if ([fm isExecutableFileAtPath:@"/usr/bin/ldid"]) ldidPath = @"/usr/bin/ldid";
        else {
            fprintf(stderr, "Missing ldid in bootstrap (%s).\n", ldidPath.UTF8String);
            return 2;
        }
    }
    if (![fm isExecutableFileAtPath:unzipPath]) {
        if ([fm isExecutableFileAtPath:@"/usr/bin/unzip"]) unzipPath = @"/usr/bin/unzip";
    }
    if (![fm isExecutableFileAtPath:uicachePath]) {
        if ([fm isExecutableFileAtPath:@"/usr/bin/uicache"]) uicachePath = @"/usr/bin/uicache";
        else {
            fprintf(stderr, "Missing uicache in bootstrap (%s).\n", uicachePath.UTF8String);
            return 3;
        }
    }

    NSString *workDir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"wljb_ipa_%@", NSUUID.UUID.UUIDString]];
    NSError *err = nil;
    if (![fm createDirectoryAtPath:workDir withIntermediateDirectories:YES attributes:nil error:&err]) {
        fprintf(stderr, "Failed creating temp dir: %s\n", err.localizedDescription.UTF8String);
        return 4;
    }

    printf("Extracting %s...\n", ipaPath.lastPathComponent.UTF8String);
    NSString *out = nil;
    int r = -1;
    if ([fm isExecutableFileAtPath:unzipPath]) {
        r = WURunCmd(unzipPath, @[@"-q", @"-o", ipaPath, @"-d", workDir], &out);
    } else if ([fm isExecutableFileAtPath:@"/usr/bin/ditto"]) {
        r = WURunCmd(@"/usr/bin/ditto", @[@"-xk", ipaPath, workDir], &out);
    } else {
        NSString *tarPath = WUJBPath(jbroot, @"/usr/bin/tar");
        if ([fm isExecutableFileAtPath:tarPath]) {
            r = WURunCmd(tarPath, @[@"-xf", ipaPath, @"-C", workDir], &out);
        }
    }
    if (r != 0) {
        fprintf(stderr, "Extraction failed (%d): %s\n", r, (out ?: @"").UTF8String);
        [fm removeItemAtPath:workDir error:nil];
        return 5;
    }

    NSString *payloadDir = [workDir stringByAppendingPathComponent:@"Payload"];
    NSString *appName = nil;
    for (NSString *item in [fm contentsOfDirectoryAtPath:payloadDir error:nil]) {
        if ([item.pathExtension.lowercaseString isEqualToString:@"app"]) {
            appName = item;
            break;
        }
    }
    if (!appName) {
        fprintf(stderr, "No Payload/*.app found inside archive.\n");
        [fm removeItemAtPath:workDir error:nil];
        return 6;
    }

    NSString *srcApp = [payloadDir stringByAppendingPathComponent:appName];
    NSString *destAppsDir = WUJBPath(jbroot, @"/Applications");
    [fm createDirectoryAtPath:destAppsDir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @(0755)} error:nil];
    NSString *destApp = [destAppsDir stringByAppendingPathComponent:appName];

    if ([fm fileExistsAtPath:destApp]) {
        printf("Replacing existing %s...\n", appName.UTF8String);
        WURunCmd(uicachePath, @[@"-u", destApp], NULL);
        [fm removeItemAtPath:destApp error:nil];
    }

    if (![fm moveItemAtPath:srcApp toPath:destApp error:&err]) {
        if (![fm copyItemAtPath:srcApp toPath:destApp error:&err]) {
            fprintf(stderr, "Failed moving app into %s: %s\n", destAppsDir.UTF8String, err.localizedDescription.UTF8String);
            [fm removeItemAtPath:workDir error:nil];
            return 7;
        }
    }

    // Mark bundle so RootHide signatures.c accepts ad-hoc Mach-O slices without CoreTrust
    [[NSData data] writeToFile:[destApp stringByAppendingPathComponent:@"_TrollStoreLite"] atomically:YES];

    printf("Signing Mach-O binaries with ldid (no CoreTrust)...\n");
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:destApp];
    int signedCount = 0;
    NSString *rel = nil;
    while ((rel = [enumerator nextObject])) {
        NSString *full = [destApp stringByAppendingPathComponent:rel];
        chown(full.fileSystemRepresentation, 0, 0);
        if (WUIsMachOFile(full)) {
            int sr = WUSignMachOAdHoc(ldidPath, full);
            if (sr != 0) {
                fprintf(stderr, "Warning: ldid returned %d for %s\n", sr, rel.UTF8String);
            } else {
                signedCount++;
            }
        }
    }
    chown(destApp.fileSystemRepresentation, 0, 0);
    chmod(destApp.fileSystemRepresentation, 0755);

    printf("Signed %d Mach-O file(s). Running uicache...\n", signedCount);
    NSString *uiOut = nil;
    int ur = WURunCmd(uicachePath, @[@"-p", destApp], &uiOut);
    if (ur != 0) {
        fprintf(stderr, "uicache -p returned %d: %s\n", ur, (uiOut ?: @"").UTF8String);
    }

    [fm removeItemAtPath:workDir error:nil];
    printf("Installed %s successfully.\n", appName.UTF8String);
    return 0;
}

static void WUPrintInfoJSON(NSString *jbroot) {
    BOOL isRH = WUIsRootHideRoot(jbroot);
    struct utsname u;
    uname(&u);
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    NSString *iosStr = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion];

    NSMutableArray *pms = [NSMutableArray new];
    NSString *appsDir = WUJBPath(jbroot, @"/Applications");
    for (NSString *item in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:appsDir error:nil]) {
        NSString *lower = item.lowercaseString;
        if ([lower isEqualToString:@"sileo.app"]) [pms addObject:@"Sileo"];
        else if ([lower isEqualToString:@"zebra.app"]) [pms addObject:@"Zebra"];
        else if ([lower isEqualToString:@"cydia.app"]) [pms addObject:@"Cydia"];
    }

    NSDictionary *info = @{
        @"bootstrap": @"Procursus (WeLoveJB)",
        @"mode": isRH ? @"RootHide" : @"Rootless",
        @"jbroot": jbroot ?: @"",
        @"ios": iosStr,
        @"arch": [NSString stringWithUTF8String:u.machine ?: "unknown"],
        @"installedPMs": pms,
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:info options:0 error:nil];
    if (data) {
        fwrite(data.bytes, 1, data.length, stdout);
        fputc('\n', stdout);
    }
}

static void WUPrintAppsJSON(NSString *jbroot) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *appsDir = WUJBPath(jbroot, @"/Applications");
    NSMutableArray *apps = [NSMutableArray new];
    for (NSString *item in [fm contentsOfDirectoryAtPath:appsDir error:nil]) {
        if (![item.pathExtension.lowercaseString isEqualToString:@"app"]) continue;
        NSString *appPath = [appsDir stringByAppendingPathComponent:item];
        NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:[appPath stringByAppendingPathComponent:@"Info.plist"]];
        NSString *bundleId = plist[@"CFBundleIdentifier"] ?: item;
        NSString *name = plist[@"CFBundleDisplayName"] ?: plist[@"CFBundleName"] ?: [item stringByDeletingPathExtension];
        NSString *version = plist[@"CFBundleShortVersionString"] ?: @"?";
        BOOL hasMarker = [fm fileExistsAtPath:[appPath stringByAppendingPathComponent:@"_TrollStoreLite"]];
        BOOL protectedApp = [bundleId isEqualToString:@"com.welovejb.util"] || [bundleId isEqualToString:@"com.roothide.manager"];
        [apps addObject:@{
            @"name": name,
            @"bundleId": bundleId,
            @"version": version,
            @"path": appPath,
            @"tsLite": @(hasMarker),
            @"removable": @(!protectedApp),
        }];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:apps options:0 error:nil];
    if (data) {
        fwrite(data.bytes, 1, data.length, stdout);
        fputc('\n', stdout);
    }
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "Usage: welovejbutil-helper <command> [args]\n");
            return 1;
        }
        if (strcmp(argv[1], "--fd") == 0) {
            // Safeguard: never treat systemhook's internal setuid trampoline args as a command
            return 0;
        }
        if (geteuid() == 0 && getuid() != 0) {
            setuid(0);
            setgid(0);
        }

        NSString *cmd = [NSString stringWithUTF8String:argv[1]];
        NSString *jbroot = WUDetectJBRoot();
        NSString *jbctl = WUJBPath(jbroot, @"/basebin/jbctl");
        NSString *uicache = WUJBPath(jbroot, @"/usr/bin/uicache");
        NSString *dpkg = WUJBPath(jbroot, @"/usr/bin/dpkg");
        NSString *aptGet = WUJBPath(jbroot, @"/usr/bin/apt-get");
        NSFileManager *fm = [NSFileManager defaultManager];

        if ([cmd isEqualToString:@"info"]) {
            WUPrintInfoJSON(jbroot);
            return 0;
        }
        if ([cmd isEqualToString:@"list-apps"]) {
            WUPrintAppsJSON(jbroot);
            return 0;
        }
        if ([cmd isEqualToString:@"uicache"]) {
            NSString *out = nil;
            int r = WURunCmd(uicache, @[@"-a"], &out);
            if (out.length) printf("%s", out.UTF8String);
            printf("UICache finished (exit %d).\n", r);
            return r;
        }
        if ([cmd isEqualToString:@"respring"]) {
            if ([fm isExecutableFileAtPath:jbctl]) {
                return WURunCmd(jbctl, @[@"respring"], NULL);
            }
            NSString *killall = WUJBPath(jbroot, @"/usr/bin/killall");
            return WURunCmd(killall, @[@"-9", @"backboardd"], NULL);
        }
        if ([cmd isEqualToString:@"safemode"]) {
            [[NSData data] writeToFile:WUJBPath(jbroot, @"/basebin/.safe_mode") atomically:YES];
            if ([fm isExecutableFileAtPath:jbctl]) {
                return WURunCmd(jbctl, @[@"respring"], NULL);
            }
            NSString *killall = WUJBPath(jbroot, @"/usr/bin/killall");
            return WURunCmd(killall, @[@"-9", @"backboardd"], NULL);
        }
        if ([cmd isEqualToString:@"userspace-reboot"]) {
            if ([fm isExecutableFileAtPath:jbctl]) {
                return WURunCmd(jbctl, @[@"reboot_userspace"], NULL);
            }
            return 1;
        }
        if ([cmd isEqualToString:@"reboot"]) {
            WUCallReboot(0x8000000000000000ULL);
            return WURunCmd(@"/sbin/reboot", @[], NULL);
        }
        if ([cmd isEqualToString:@"kernel-panic"]) {
            kill(1, SIGKILL);
            return 0;
        }
        if ([cmd isEqualToString:@"link-bootstrap"]) {
            if (WUIsRootHideRoot(jbroot)) {
                printf("RootHide uses randomized jbroot; running uicache -a instead of creating /var/jb.\n");
                return WURunCmd(uicache, @[@"-a"], NULL);
            }
            [fm removeItemAtPath:@"/var/jb" error:nil];
            NSError *err = nil;
            if (![fm createSymbolicLinkAtPath:@"/var/jb" withDestinationPath:jbroot error:&err]) {
                fprintf(stderr, "Failed linking /var/jb: %s\n", err.localizedDescription.UTF8String);
                return 1;
            }
            WURunCmd(uicache, @[@"-a"], NULL);
            printf("Linked /var/jb -> %s\n", jbroot.UTF8String);
            return 0;
        }
        if ([cmd isEqualToString:@"unlink-bootstrap"]) {
            if (WUIsRootHideRoot(jbroot)) {
                printf("RootHide does not use /var/jb; unregistering jailbreak apps only.\n");
            }
            NSString *appsDir = WUJBPath(jbroot, @"/Applications");
            for (NSString *item in [fm contentsOfDirectoryAtPath:appsDir error:nil]) {
                if ([item.pathExtension.lowercaseString isEqualToString:@"app"] && ![item isEqualToString:@"WeLoveJBUtil.app"]) {
                    WURunCmd(uicache, @[@"-u", [appsDir stringByAppendingPathComponent:item]], NULL);
                }
            }
            if (!WUIsRootHideRoot(jbroot)) {
                [fm removeItemAtPath:@"/var/jb" error:nil];
                printf("Unlinked /var/jb.\n");
            }
            return 0;
        }
        if ([cmd isEqualToString:@"remove-jailbreak"]) {
            NSString *appsDir = WUJBPath(jbroot, @"/Applications");
            for (NSString *item in [fm contentsOfDirectoryAtPath:appsDir error:nil]) {
                if ([item.pathExtension.lowercaseString isEqualToString:@"app"]) {
                    WURunCmd(uicache, @[@"-u", [appsDir stringByAppendingPathComponent:item]], NULL);
                }
            }
            for (NSString *dir in @[@"/var/containers/Bundle/Application/", @"/var/mobile/Containers/Shared/AppGroup/"]) {
                for (NSString *item in [fm contentsOfDirectoryAtPath:dir error:nil]) {
                    if ([item hasPrefix:@".jbroot-"] && item.length == 24) {
                        [fm removeItemAtPath:[dir stringByAppendingPathComponent:item] error:nil];
                    }
                }
            }
            if (!WUIsRootHideRoot(jbroot)) {
                NSString *parent = [jbroot stringByDeletingLastPathComponent];
                if ([parent.lastPathComponent hasPrefix:@"dopamine-"]) {
                    [fm removeItemAtPath:parent error:nil];
                }
                [fm removeItemAtPath:@"/var/jb" error:nil];
            }
            WUCallReboot(0x8000000000000000ULL);
            return 0;
        }
        if ([cmd isEqualToString:@"install-deb"] && argc >= 3) {
            NSString *debPath = [NSString stringWithUTF8String:argv[2]];
            NSString *out = nil;
            int r = WURunCmd(dpkg, @[@"-i", debPath], &out);
            if (out.length) printf("%s", out.UTF8String);
            if (r != 0 && [fm isExecutableFileAtPath:aptGet]) {
                NSString *fixOut = nil;
                WURunCmd(aptGet, @[@"-f", @"-y", @"install"], &fixOut);
                if (fixOut.length) printf("%s", fixOut.UTF8String);
            }
            WURunCmd(uicache, @[@"-a"], NULL);
            return r;
        }
        if ([cmd isEqualToString:@"apt-install"] && argc >= 3) {
            NSString *pkg = [NSString stringWithUTF8String:argv[2]];
            NSString *updOut = nil;
            WURunCmd(aptGet, @[@"update"], &updOut);
            if (updOut.length) printf("%s", updOut.UTF8String);
            NSString *instOut = nil;
            int r = WURunCmd(aptGet, @[@"install", @"-y", @"--allow-unauthenticated", pkg], &instOut);
            if (instOut.length) printf("%s", instOut.UTF8String);
            WURunCmd(uicache, @[@"-a"], NULL);
            return r;
        }
        if ([cmd isEqualToString:@"install-ipa"] && argc >= 3) {
            return WUInstallIPAPackage(jbroot, [NSString stringWithUTF8String:argv[2]]);
        }
        if ([cmd isEqualToString:@"uninstall-app"] && argc >= 3) {
            NSString *target = [NSString stringWithUTF8String:argv[2]];
            NSString *appsDir = [WUJBPath(jbroot, @"/Applications") stringByStandardizingPath];
            NSString *stdTarget = [target stringByStandardizingPath];
            if (![stdTarget hasPrefix:appsDir] || ![stdTarget.pathExtension.lowercaseString isEqualToString:@"app"]) {
                fprintf(stderr, "Refusing to remove invalid path: %s\n", stdTarget.UTF8String);
                return 1;
            }
            WURunCmd(uicache, @[@"-u", stdTarget], NULL);
            NSError *err = nil;
            if (![fm removeItemAtPath:stdTarget error:&err]) {
                fprintf(stderr, "Remove failed: %s\n", err.localizedDescription.UTF8String);
                return 2;
            }
            printf("Removed %s.\n", stdTarget.lastPathComponent.UTF8String);
            return 0;
        }

        fprintf(stderr, "Unknown command: %s\n", cmd.UTF8String);
        return 1;
    }
}
