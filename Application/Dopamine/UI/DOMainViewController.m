//
//  DOMainViewController.m
//  Dopamine
//
//  Created by tomt000 on 08/01/2024.
//

#import "DOMainViewController.h"
#import "DOUIManager.h"
#import "DOEnvironmentManager.h"
#import "DOJailbreaker.h"
#import "DOGlobalAppearance.h"
#import "DOActionMenuButton.h"
#import "DOUpdateViewController.h"
#import "DOLogCrashViewController.h"
#import <pthread.h>
#import <sys/sysctl.h>
#import <libjailbreak/libjailbreak.h>

#import "DOLiquidGlassView.h"
#import "DODesignSystem.h"
#import "DOThemeManager.h"
#import "DOSnowEffectView.h"
#import "DOTetEffectView.h"

static UIImage *DOMakeBrandWordmarkImage(void)
{
    NSString *text = @"WeLoveJB";
    UIFont *font = [UIFont systemFontOfSize:40 weight:UIFontWeightHeavy];
    NSDictionary<NSAttributedStringKey, id> *attributes = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: [UIColor whiteColor],
    };
    CGSize textSize = [text sizeWithAttributes:attributes];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(ceil(textSize.width), ceil(textSize.height))];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull rendererContext) {
        [text drawAtPoint:CGPointZero withAttributes:attributes];
    }];
}

@interface DOMainViewController ()

@property DOJailbreakButton *jailbreakBtn;
@property NSArray<NSLayoutConstraint *> *jailbreakButtonConstraints;
@property (nonatomic, weak) DOHeaderView *headerView;
@property (nonatomic, weak) DOActionMenuView *actionView;
@property DOActionMenuButton *updateButton;
@property(nonatomic) BOOL hideStatusBar;
@property(nonatomic) BOOL hideHomeIndicator;
@property(nonatomic, strong) DOLiquidGlassView *backgroundGlassView;
@property(nonatomic, strong) DOSnowEffectView *snowEffectView;
@property(nonatomic, strong) DOTetEffectView *tetEffectView;
// UI adapter state: the backend jailbreak run is one-shot per process.
@property(nonatomic) BOOL jailbreakStarted;
@property(nonatomic) BOOL startedDirectRemove;

@end

@implementation DOMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self registerAnimationObservers];
    [self setupBackgroundGlass];
    [self setupStack];
    [self updateThemeEffects];
}

- (void)registerAnimationObservers {
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(handleAppDidEnterBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [center addObserver:self selector:@selector(handleAppWillEnterForeground:) name:UIApplicationWillEnterForegroundNotification object:nil];
    [center addObserver:self selector:@selector(handleReduceMotionChanged:) name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(handleAnimationPreferencesChanged:) name:DOAnimationPreferencesDidChangeNotification object:nil];
}

- (void)setupBackgroundGlass {
    NSString *currentTheme = [[DOThemeManager sharedInstance] enabledTheme].key;
    _backgroundGlassView = [[DOLiquidGlassView alloc] initWithFrame:self.view.bounds theme:currentTheme style:DOLiquidGlassStyleBackground];
    // Keep the wallpaper softly visible behind the frosted glass cards.
    _backgroundGlassView.alpha = 0.35;
    _backgroundGlassView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view insertSubview:_backgroundGlassView atIndex:0];
}

- (void)updateThemeEffects {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf updateThemeEffects];
        });
        return;
    }

    NSString *currentTheme = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"";
    [_backgroundGlassView setTheme:currentTheme];
    // Reduce Motion: no particle effects. The theme colors still show.
    BOOL reduceMotion = [DODesignSystem isReduceMotionEnabled];
    BOOL motionAllowed = [DODesignSystem isAnimationsEnabled] && [DODesignSystem isSeasonalEffectsEnabled];
    BOOL wantsSnow = [currentTheme isEqualToString:@"christmas"] && !reduceMotion && motionAllowed;
    BOOL wantsTet = [currentTheme isEqualToString:@"tet"] && !reduceMotion && motionAllowed;

    if (!wantsSnow) {
        [self removeSnowEffectView];
    }
    if (!wantsTet) {
        [self removeTetEffectView];
    }

    if (wantsSnow && !self.snowEffectView) {
        DOSnowEffectView *snowView = [[DOSnowEffectView alloc] initWithFrame:self.view.bounds];
        snowView.userInteractionEnabled = NO;
        snowView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.view insertSubview:snowView aboveSubview:_backgroundGlassView];
        [snowView startSnowing];
        self.snowEffectView = snowView;
    }

    if (wantsTet && !self.tetEffectView) {
        DOTetEffectView *tetView = [[DOTetEffectView alloc] initWithFrame:self.view.bounds];
        tetView.userInteractionEnabled = NO;
        tetView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.view insertSubview:tetView aboveSubview:_backgroundGlassView];
        [tetView startEffect];
        self.tetEffectView = tetView;
    }
}

- (void)removeSnowEffectView {
    if (!self.snowEffectView) {
        return;
    }
    [self.snowEffectView stopSnowing];
    [self.snowEffectView removeFromSuperview];
    self.snowEffectView = nil;
}

- (void)removeTetEffectView {
    if (!self.tetEffectView) {
        return;
    }
    [self.tetEffectView stopEffect];
    [self.tetEffectView removeFromSuperview];
    self.tetEffectView = nil;
}

- (void)pauseSeasonalEffects {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf pauseSeasonalEffects];
        });
        return;
    }
    [self.snowEffectView pauseAnimation];
    [self.tetEffectView pauseAnimation];
}

- (void)resumeSeasonalEffects {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf resumeSeasonalEffects];
        });
        return;
    }
    [self.snowEffectView resumeAnimation];
    [self.tetEffectView resumeAnimation];
}

- (void)handleAppDidEnterBackground:(NSNotification *)notification {
    [self pauseSeasonalEffects];
}

- (void)handleAppWillEnterForeground:(NSNotification *)notification {
    // Refresh theme effects so the UI never shows stale state after background.
    [self updateThemeEffects];
    [self resumeSeasonalEffects];
}

- (void)handleReduceMotionChanged:(NSNotification *)notification {
    [self updateThemeEffects];
}

- (void)handleAnimationPreferencesChanged:(NSNotification *)notification {
    [self updateThemeEffects];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self.snowEffectView stopSnowing];
    [self.tetEffectView stopEffect];
}

-(void)setupStack
{
    UIStackView *stackView = [[UIStackView alloc] init];
    [stackView setAxis:UILayoutConstraintAxisVertical];
    [stackView setAlignment:UIStackViewAlignmentTrailing];
    [stackView setDistribution:UIStackViewDistributionEqualSpacing];
    [stackView setTranslatesAutoresizingMaskIntoConstraints:NO];

    [self.view addSubview:stackView];


    int statusBarHeight = fmax(15, [[UIApplication sharedApplication] keyWindow].safeAreaInsets.top - 20);
    UILayoutGuide *safeAreaGuide = self.view.safeAreaLayoutGuide;

    // Keep the preferred stack proportions, but let the safe area compress the
    // stack on short screens (for example small iPhones and landscape).
    NSLayoutConstraint *stackHeightConstraint = [stackView.heightAnchor constraintEqualToAnchor:self.view.heightAnchor multiplier:([DOGlobalAppearance isHomeButtonDevice] ? 0.78 : 0.73)];
    stackHeightConstraint.priority = UILayoutPriorityDefaultHigh;

    [NSLayoutConstraint activateConstraints:@[
        [stackView.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:statusBarHeight],//-35
        [stackView.topAnchor constraintGreaterThanOrEqualToAnchor:safeAreaGuide.topAnchor constant:12],
        [stackView.bottomAnchor constraintLessThanOrEqualToAnchor:safeAreaGuide.bottomAnchor constant:-12],
        stackHeightConstraint
    ]];

    if ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad)
    {
        NSLayoutConstraint *relativeWidthConstraint = [stackView.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.8];
        relativeWidthConstraint.priority = UILayoutPriorityDefaultHigh;
        NSLayoutConstraint *maxWidthConstraint = [stackView.widthAnchor constraintLessThanOrEqualToConstant:UI_IPAD_MAX_WIDTH];
        maxWidthConstraint.priority = UILayoutPriorityRequired;

        [NSLayoutConstraint activateConstraints:@[
            relativeWidthConstraint,
            maxWidthConstraint,
            [stackView.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor]
        ]];
    }
    else
    {
        [NSLayoutConstraint activateConstraints:@[
            [stackView.leadingAnchor constraintEqualToAnchor:safeAreaGuide.leadingAnchor constant:UI_PADDING],
            [stackView.trailingAnchor constraintEqualToAnchor:safeAreaGuide.trailingAnchor constant:-UI_PADDING],
        ]];
    }

    //Header
    DOHeaderView *headerView = [[DOHeaderView alloc] initWithImage: DOMakeBrandWordmarkImage() subtitles: @[
        [DOGlobalAppearance mainSubtitleString:[[DOEnvironmentManager sharedManager] versionSupportString]],
        [DOGlobalAppearance secondarySubtitleString:DOLocalizedString(@"Credits_Made_By")],
    ]];
    
    [stackView addArrangedSubview:headerView];
    self.headerView = headerView;

    [NSLayoutConstraint activateConstraints:@[
        [headerView.leadingAnchor constraintEqualToAnchor:stackView.leadingAnchor],
        [headerView.trailingAnchor constraintEqualToAnchor:stackView.trailingAnchor]
    ]];

    [DODesignSystem animateEntranceForView:headerView delay:0.0];
    
    //Action Menu
    DOEnvironmentManager *envManager = [DOEnvironmentManager sharedManager];
    NSMutableArray<UIAction *> *menuActions = [NSMutableArray arrayWithArray:@[
        [UIAction actionWithTitle:DOLocalizedString(@"Menu_Settings_Title") image:[UIImage systemImageNamed:@"gearshape" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"settings" handler:^(__kindof UIAction * _Nonnull action) {
            // Ignore extra taps while another screen is already pushed.
            if (self.navigationController.topViewController != self) return;
            [self.navigationController pushViewController:[[DOSettingsController alloc] init] animated:YES];
        }],
        [UIAction actionWithTitle:DOLocalizedString(@"Menu_Restart_SpringBoard_Title") image:[UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"respring" handler:^(__kindof UIAction * _Nonnull action) {
            [self fadeToBlack:^{
                [[DOEnvironmentManager sharedManager] respring];
            }];
        }],
        [UIAction actionWithTitle:DOLocalizedString(@"Menu_Reboot_Userspace_Title") image:[UIImage systemImageNamed:@"arrow.clockwise.circle" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"reboot-userspace" handler:^(__kindof UIAction * _Nonnull action) {
            [self fadeToBlack:^{
                [[DOEnvironmentManager sharedManager] rebootUserspace];
            }];
        }],
        [UIAction actionWithTitle:DOLocalizedString(@"Menu_Credits_Title") image:[UIImage systemImageNamed:@"info.circle" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"credits" handler:^(__kindof UIAction * _Nonnull action) {
            // Ignore extra taps while another screen is already pushed.
            if (self.navigationController.topViewController != self) return;
            [self.navigationController pushViewController:[[DOCreditsViewController alloc] init] animated:YES];
        }]
    ]];

    BOOL showRemoveJailbreak = !envManager.isJailbroken && envManager.isSupported && (!envManager.isInstalledThroughTrollStore || envManager.isBootstrapped);
    if (showRemoveJailbreak) {
        __weak typeof(self) weakSelf = self;
        [menuActions addObject:[UIAction actionWithTitle:DOLocalizedString(@"Button_Remove_Jailbreak") image:[UIImage systemImageNamed:@"trash" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"remove-jailbreak" handler:^(__kindof UIAction * _Nonnull action) {
            [weakSelf confirmRemoveJailbreak];
        }]];
    }

    DOActionMenuView *actionView = [[DOActionMenuView alloc] initWithActions:menuActions delegate:self];
    
    [stackView addArrangedSubview: actionView];
    self.actionView = actionView;

    [NSLayoutConstraint activateConstraints:@[
        [actionView.leadingAnchor constraintEqualToAnchor:stackView.leadingAnchor],
        [actionView.trailingAnchor constraintEqualToAnchor:stackView.trailingAnchor],
    ]];

    [DODesignSystem animateEntranceForView:actionView delay:0.06];
    
    
    UIView *buttonPlaceHolder = [[UIView alloc] init];
    [buttonPlaceHolder setTranslatesAutoresizingMaskIntoConstraints:NO];
    [stackView addArrangedSubview:buttonPlaceHolder];
    [NSLayoutConstraint activateConstraints:@[
        [buttonPlaceHolder.heightAnchor constraintEqualToConstant:60]
    ]];
    
    //Jailbreak Button
    BOOL isJailbroken = [[DOEnvironmentManager sharedManager] isJailbroken] || [[DOEnvironmentManager sharedManager] isJailbrokenWithOtherJailbreak];
    BOOL isSupported = [[DOEnvironmentManager sharedManager] isSupported];

    NSString *jailbreakButtonTitle = [self jailbreakButtonTitle];
        
    UIImage *jailbreakButtonImage;
    if (isSupported)
        jailbreakButtonImage = [UIImage systemImageNamed:@"lock.open" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]];
    else
        jailbreakButtonImage = [UIImage systemImageNamed:@"lock.slash" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]];
    
    self.jailbreakBtn = [[DOJailbreakButton alloc] initWithAction: [UIAction actionWithTitle:jailbreakButtonTitle image:jailbreakButtonImage identifier:@"jailbreak" handler:^(__kindof UIAction * _Nonnull action) {

        // UI adapter guard: ignore extra taps while a jailbreak flow is active or done.
        if (self.jailbreakStarted) {
            return;
        }

/********************************** roothide specific ************************************/
        if(otherJailbreakActived(false)) {
            UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Error") message:DOLocalizedString(@"Your device currently has another jailbreak activated, please reboot device.") preferredStyle:UIAlertControllerStyleAlert];
            UIAlertAction *rebootAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                //exit(0);
            }];
            [alertController addAction:rebootAction];
            [self presentViewController:alertController animated:YES completion:nil];
            return;
        }
/********************************** roothide specific ************************************/

        [self beginJailbreakFlow];
        
    }]];
    self.jailbreakBtn.expandedTopReferenceView = headerView;
    self.jailbreakBtn.enabled = !isJailbroken && isSupported;

    [self.view addSubview:self.jailbreakBtn];

    [NSLayoutConstraint activateConstraints:(self.jailbreakButtonConstraints = @[
        [self.jailbreakBtn.leadingAnchor constraintEqualToAnchor:stackView.leadingAnchor],
        [self.jailbreakBtn.trailingAnchor constraintEqualToAnchor:stackView.trailingAnchor],
        [self.jailbreakBtn.heightAnchor constraintEqualToAnchor:buttonPlaceHolder.heightAnchor],
        [self.jailbreakBtn.centerYAnchor constraintEqualToAnchor:buttonPlaceHolder.centerYAnchor]
    ])];

    [DODesignSystem animateEntranceForView:self.jailbreakBtn delay:0.12];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.1 * NSEC_PER_SEC), dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        if ([[DOUIManager sharedInstance] environmentUpdateAvailable])
        {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self setupUpdateAvailable:YES];
            });
        }
        else if ([[DOUIManager sharedInstance] isUpdateAvailable])
        {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self setupUpdateAvailable:NO];
            });
        }
    });
}

- (NSString *)jailbreakButtonTitle
{
    BOOL isJailbroken = [[DOEnvironmentManager sharedManager] isJailbroken];
    BOOL isSupported = [[DOEnvironmentManager sharedManager] isSupported];
    BOOL removeJailbreakEnabled = [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:@"removeJailbreakEnabled" fallback:NO];

    NSString *jailbreakButtonTitle = DOLocalizedString(@"Button_Jailbreak_Title");
    if (!isSupported)
        jailbreakButtonTitle = DOLocalizedString(@"Unsupported");
    else if (isJailbroken)
        jailbreakButtonTitle = DOLocalizedString(@"Status_Title_Jailbroken");
    else if (removeJailbreakEnabled)
        jailbreakButtonTitle = DOLocalizedString(@"Button_Remove_Jailbreak");
    
    return jailbreakButtonTitle;
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self.jailbreakBtn.button setTitle:[self jailbreakButtonTitle] forState:UIControlStateNormal];
    [self updateThemeEffects];
}

- (void)beginJailbreakFlow
{
    self.jailbreakStarted = YES;

    [self.actionView hide];
    [self.jailbreakBtn expandButton:self.jailbreakButtonConstraints];

    self.updateButton.userInteractionEnabled = NO;
    DOHeaderView *headerView = self.headerView;
    [DODesignSystem animateWithSpringDuration:0.75 animations:^{
        [headerView setTransform:CGAffineTransformMakeTranslation(0, -25)];
        self.updateButton.alpha = 0;
    } completion:nil];

    [self startJailbreak];
}

- (void)confirmRemoveJailbreak
{
    if (self.jailbreakStarted || self.navigationController.topViewController != self) {
        return;
    }

    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Alert_Remove_Jailbreak_Title")
                                                                             message:DOLocalizedString(@"Alert_Remove_Jailbreak_Pressed_Body")
                                                                      preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Cancel") style:UIAlertActionStyleCancel handler:nil];
    UIAlertAction *removeAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Remove_Jailbreak") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        if (self.jailbreakStarted) {
            return;
        }
        DOEnvironmentManager *envManager = [DOEnvironmentManager sharedManager];
        if (envManager.isInstalledThroughTrollStore) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                NSError *removeError = [envManager deleteBootstrap];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (removeError) {
                        UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Log_Error")
                                                                                          message:[self displayMessageForError:removeError]
                                                                                   preferredStyle:UIAlertControllerStyleAlert];
                        [errAlert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil]];
                        [self presentViewController:errAlert animated:YES completion:nil];
                        return;
                    }
                    if (gSystemInfo.jailbreakInfo.rootPath) {
                        free(gSystemInfo.jailbreakInfo.rootPath);
                        gSystemInfo.jailbreakInfo.rootPath = NULL;
                        [envManager locateJailbreakRoot];
                    }
                    NSMutableArray<UIAction *> *remainingActions = [NSMutableArray new];
                    for (UIAction *existingAction in self.actionView.actions) {
                        if (![existingAction.identifier isEqualToString:@"remove-jailbreak"]) {
                            [remainingActions addObject:existingAction];
                        }
                    }
                    [self.actionView setActions:remainingActions];

                    UIAlertController *doneAlert = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Removed_Jailbreak_Alert_Title")
                                                                                       message:DOLocalizedString(@"Removed_Jailbreak_Alert_Message")
                                                                                preferredStyle:UIAlertControllerStyleAlert];
                    [doneAlert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil]];
                    [self presentViewController:doneAlert animated:YES completion:nil];
                });
            });
            return;
        }

        if (otherJailbreakActived(false)) {
            UIAlertController *otherAlert = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Error")
                                                                                message:DOLocalizedString(@"Your device currently has another jailbreak activated, please reboot device.")
                                                                         preferredStyle:UIAlertControllerStyleAlert];
            [otherAlert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:otherAlert animated:YES completion:nil];
            return;
        }

        self.startedDirectRemove = YES;
        [[DOPreferenceManager sharedManager] setPreferenceValue:@YES forKey:@"removeJailbreakEnabled"];
        [self.jailbreakBtn.button setTitle:DOLocalizedString(@"Button_Remove_Jailbreak") forState:UIControlStateNormal];
        [self beginJailbreakFlow];
    }];

    [alertController addAction:cancelAction];
    [alertController addAction:removeAction];
    [self presentViewController:alertController animated:YES completion:nil];
}

- (NSString *)displayMessageForError:(NSError *)error
{
    NSString *message = [error localizedDescription] ?: DOLocalizedString(@"Log_Error");
    // Frontend branding adapter: keep the real error object and log record,
    // only change the app name that the user sees.
    return [message stringByReplacingOccurrencesOfString:@"Dopamine" withString:@"WeLoveJB"];
}

- (void)startJailbreak
{
    DOJailbreaker *jailbreaker = [[DOJailbreaker alloc] init];

    [[DOUIManager sharedInstance] startLogCapture];
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0), ^{
        if ([jailbreaker contiguousMappingWorkaroundNeeded]) {
            
            cpu_subtype_t cpuFamily = 0;
            size_t cpuFamilySize = sizeof(cpuFamily);
            sysctlbyname("hw.cpufamily", &cpuFamily, &cpuFamilySize, NULL, 0);
            NSString *workaroundMessage = DOLocalizedString(@"Respring_Required_Message");
            if (cpuFamily == CPUFAMILY_ARM_TYPHOON) {
                workaroundMessage = [workaroundMessage stringByAppendingString:[NSString stringWithFormat:@"\n\n%@", DOLocalizedString(@"Respring_Required_Notice_A8")]];
            }

            UIAlertController *contiguousMappingWorkaroundAlertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Respring_Required") message:workaroundMessage preferredStyle:UIAlertControllerStyleAlert];
            
            UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Respring_Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
                exit(0);
            }];
            
            UIAlertAction *workaroundAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Apply_Workaround") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [jailbreaker applyContiguousMappingWorkaround];
            }];
            
            [contiguousMappingWorkaroundAlertController addAction:cancelAction];
            [contiguousMappingWorkaroundAlertController addAction:workaroundAction];
            contiguousMappingWorkaroundAlertController.preferredAction = workaroundAction;

            dispatch_async(dispatch_get_main_queue(), ^{
                [self presentViewController:contiguousMappingWorkaroundAlertController animated:YES completion:nil];
            });
            return;
        }

        //We need to get the preconfig mutex to start the jailbreak (self.jailbreakBtn.canStartJailbreak)
        [self.jailbreakBtn lockMutex];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.hideHomeIndicator = YES;
        });

        NSError *error;
        BOOL didRemove = NO;
        BOOL showLogs = YES;
        [jailbreaker runWithError:&error didRemoveJailbreak:&didRemove showLogs:&showLogs];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.startedDirectRemove && error) {
                [[DOPreferenceManager sharedManager] setPreferenceValue:@NO forKey:@"removeJailbreakEnabled"];
            }
            if (error && showLogs) {
                [[DOUIManager sharedInstance] sendLog:[NSString stringWithFormat:@"Jailbreak failed with error: %@", error] debug:NO];
                [self.navigationController pushViewController:[[DOLogCrashViewController alloc] initWithTitle:[self displayMessageForError:error]] animated:YES];
            }
            else if (error && !showLogs) {
                // Used when there is an error that is explainable in such detail that additional logs are not needed
                UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Log_Error") message:[self displayMessageForError:error] preferredStyle:UIAlertControllerStyleAlert];
                UIAlertAction *rebootAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Reboot") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                    exec_cmd_trusted(JBROOT_PATH("/sbin/reboot"), NULL);
                }];
                [alertController addAction:rebootAction];
                [self presentViewController:alertController animated:YES completion:nil];
            }
            else if (didRemove) {
                UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Removed_Jailbreak_Alert_Title") message:DOLocalizedString(@"Removed_Jailbreak_Alert_Message") preferredStyle:UIAlertControllerStyleAlert];
                UIAlertAction *rebootAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                    exit(0);
                }];
                [alertController addAction:rebootAction];
                [self presentViewController:alertController animated:YES completion:nil];
            }
            else {
                // No errors
                [[DOUIManager sharedInstance] completeJailbreak];
                [self fadeToBlack: ^{
                    [jailbreaker finalize];
                }];
            }
        });
        [self.jailbreakBtn unlockMutex];
    });
}

-(void)setupUpdateAvailable:(BOOL)environmentUpdate
{
    if (self.jailbreakBtn.didExpand)
        return;

    NSString *title = environmentUpdate ? DOLocalizedString(@"Button_Update_Environment") : DOLocalizedString(@"Button_Update_Available");
    
    NSString *releaseFrom = [[DOUIManager sharedInstance] getLaunchedReleaseTag];
    NSString *releaseTo = [[DOUIManager sharedInstance] getLatestReleaseTag];

    if (environmentUpdate)
    {
/************************************* roothide specfic ***********************************/
        releaseFrom = [[DOEnvironmentManager sharedManager] jailbrokenVersionRootHide];
/************************************* roothide specfic ***********************************/
        releaseTo = [[DOUIManager sharedInstance] getLaunchedReleaseTag];
    }

    self.updateButton = [DOActionMenuButton buttonWithAction:[UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"arrow.down.circle" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"update-available" handler:^(__kindof UIAction * _Nonnull action) {
        // Ignore extra taps while another screen is already pushed.
        if (self.navigationController.topViewController != self) return;
        [self.navigationController pushViewController:[[DOUpdateViewController alloc] initFromTag:releaseFrom toTag:releaseTo] animated:YES];
    }] chevron:NO];

    self.updateButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.updateButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.updateButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.updateButton.heightAnchor constraintEqualToConstant:UI_MIN_TOUCH_TARGET],
        [self.updateButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20],
        [self.updateButton.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [self.updateButton.bottomAnchor constraintEqualToAnchor:self.jailbreakBtn.topAnchor constant:[DOGlobalAppearance isHomeButtonDevice] ? -10 : -20]
    ]];

    [self.updateButton setTransform:CGAffineTransformMakeTranslation(0, 25)];
    [self.updateButton setAlpha:0];
    [DODesignSystem animateWithSpring:^{
        [self.updateButton setTransform:CGAffineTransformIdentity];
        [self.updateButton setAlpha:1];
    }];
}

-(void)simulateJailbreak
{
    // Let's simulate a "jailbreak" using grand central dispatch

    DOUIManager *uiManager = [DOUIManager sharedInstance];

    static BOOL didFinish = NO; //not thread safe lol
    

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [uiManager completeJailbreak];
        [uiManager sendLog:@"Rebooting Userspace" debug: NO];
        didFinish = YES;
        [self fadeToBlack: ^{

        }];
    });

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [NSThread sleepForTimeInterval:0.2];
        [uiManager sendLog:@"Launching kexploitd" debug: NO];
        [NSThread sleepForTimeInterval:0.5];
        [uiManager sendLog:@"Launching oobPCI" debug: NO];
        [NSThread sleepForTimeInterval:0.15];
        [uiManager sendLog:@"Gaining r/w" debug: NO];
        [NSThread sleepForTimeInterval:0.8];
        [uiManager sendLog:@"Patchfinding" debug: NO];
        NSArray *types = @[@"AMFI", @"PAC", @"KTRR", @"KPP", @"PPL", @"KPF", @"APRR", @"AMCC", @"PAN", @"PXN", @"ASLR", @"OPA"]; //Ever heard of the legendary opa bypass
        while (true)
        {
            [NSThread sleepForTimeInterval:0.6 * rand() / RAND_MAX];
            if (didFinish) break;
            NSString *type = types[arc4random_uniform((uint32_t)types.count)];
            [uiManager sendLog:[NSString stringWithFormat:@"Bypassing %@", type] debug: NO];
        }
    });
}

- (void)fadeToBlack:(void (^)(void))completion
{
    static bool didFade = false;
    if (didFade)
        return;
    didFade = true;
    UIView *mainView = self.parentViewController.view;
    float deviceCornerRadius = [[[UIScreen mainScreen] valueForKey:@"_displayCornerRadius"] floatValue];

    mainView.layer.cornerRadius = deviceCornerRadius;
    mainView.layer.cornerCurve = kCACornerCurveContinuous;
    mainView.layer.masksToBounds = YES;
    
    self.hideStatusBar = YES;

    [DODesignSystem animateWithSpring:^{
        mainView.transform = CGAffineTransformMakeScale(0.9, 0.9);
        mainView.alpha = 0.0;
    } completion:^(BOOL success) {
        completion();
    }];
}

#pragma mark - Action Menu Delegate

- (BOOL)actionMenuShowsChevronForAction:(UIAction *)action
{
    if ([action.identifier isEqualToString:@"settings"] || [action.identifier isEqualToString:@"credits"] || [action.identifier isEqualToString:@"remove-jailbreak"]) return YES;
    return NO;
}

- (BOOL)actionMenuActionIsEnabled:(UIAction *)action
{
    if ([action.identifier isEqualToString:@"respring"] || [action.identifier isEqualToString:@"reboot-userspace"]) {
        return [[DOEnvironmentManager sharedManager] isJailbroken];
    }
    return YES;
}

#pragma mark - Status Bar

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

- (BOOL)prefersStatusBarHidden
{
    return self.hideStatusBar;
}

- (BOOL)prefersHomeIndicatorAutoHidden
{
    return self.hideHomeIndicator;
}

- (void)setHideStatusBar:(BOOL)hideStatusBar
{
    _hideStatusBar = hideStatusBar;
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)setHideHomeIndicator:(BOOL)hideHomeIndicator
{
    _hideHomeIndicator = hideHomeIndicator;
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
}

@end
