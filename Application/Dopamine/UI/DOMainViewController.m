//
//  DOMainViewController.m
//  WeLoveJB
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
#import "DOHomeLogPanelView.h"
#import "DOJailbreakModePickerView.h"
#import "DOIPAInstallerViewController.h"
#import <pthread.h>
#import <sys/sysctl.h>
#import <libjailbreak/libjailbreak.h>

#import "DOLiquidGlassView.h"
#import "DODesignSystem.h"
#import "DOThemeManager.h"
#import "DOSnowEffectView.h"
#import "DOTetEffectView.h"

typedef NS_ENUM(NSInteger, DOMainTab) {
    DOMainTabHome = 0,
    DOMainTabSettings = 1,
    DOMainTabInstallIPA = 2,
    DOMainTabCredits = 3,
};

static UIImage *DOMakeBrandWordmarkImage(void)
{
    NSString *text = @"WeLoveJB";
    UIFont *font = [UIFont systemFontOfSize:38 weight:UIFontWeightHeavy];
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
@property (nonatomic, strong) DOHomeLogPanelView *homeLogPanel;
@property (nonatomic, strong) UIView *homeContainerView;
@property (nonatomic, strong) UIView *tabContentView;
@property (nonatomic, strong) UIViewController *activeChildVC;
@property (nonatomic, strong) DOSettingsController *settingsVC;
@property (nonatomic, strong) DOIPAInstallerViewController *ipaInstallerVC;
@property (nonatomic, strong) DOCreditsViewController *creditsVC;

@property (nonatomic, strong) UIButton *drawerButton;
@property (nonatomic, strong) UIView *drawerDimView;
@property (nonatomic, strong) DOLiquidGlassView *drawerPanel;
@property (nonatomic, strong) NSLayoutConstraint *drawerLeadingConstraint;
@property (nonatomic, strong) NSArray<UIButton *> *drawerTabButtons;
@property (nonatomic, assign) BOOL drawerOpen;
@property (nonatomic, assign) DOMainTab currentTab;

@property (nonatomic, strong) UIView *modePickerOverlay;
@property (nonatomic, strong) DOJailbreakModePickerView *modePickerView;

@property DOActionMenuButton *updateButton;
@property (nonatomic) BOOL hideStatusBar;
@property (nonatomic) BOOL hideHomeIndicator;
@property (nonatomic, strong) DOLiquidGlassView *backgroundGlassView;
@property (nonatomic, strong) DOSnowEffectView *snowEffectView;
@property (nonatomic, strong) DOTetEffectView *tetEffectView;
// UI adapter state: the backend jailbreak run is one-shot per process.
@property (nonatomic) BOOL jailbreakStarted;
@property (nonatomic) BOOL startedDirectRemove;

@end

@implementation DOMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.currentTab = DOMainTabHome;
    [self registerAnimationObservers];
    [self setupBackgroundGlass];
    [self setupTabContainer];
    [self setupStack];
    [self setupDrawer];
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
    // ~10% clearer than before so the wallpaper stays clearly visible through frosted glass.
    _backgroundGlassView.alpha = 0.22;
    _backgroundGlassView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view insertSubview:_backgroundGlassView atIndex:0];
}

- (void)setupTabContainer {
    self.homeContainerView = [[UIView alloc] init];
    self.homeContainerView.translatesAutoresizingMaskIntoConstraints = NO;
    self.homeContainerView.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.homeContainerView];

    self.tabContentView = [[UIView alloc] init];
    self.tabContentView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabContentView.backgroundColor = [UIColor clearColor];
    self.tabContentView.hidden = YES;
    [self.view addSubview:self.tabContentView];

    [NSLayoutConstraint activateConstraints:@[
        [self.homeContainerView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.homeContainerView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.homeContainerView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.homeContainerView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.tabContentView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tabContentView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tabContentView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tabContentView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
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
    [self.drawerPanel setTheme:currentTheme];
    BOOL reduceMotion = [DODesignSystem isReduceMotionEnabled];
    BOOL motionAllowed = [DODesignSystem isAnimationsEnabled] && [DODesignSystem isSeasonalEffectsEnabled];
    BOOL wantsSnow = [currentTheme isEqualToString:@"christmas"] && !reduceMotion && motionAllowed;
    BOOL wantsTet = [currentTheme isEqualToString:@"tet"] && !reduceMotion && motionAllowed;

    if (!wantsSnow) [self removeSnowEffectView];
    if (!wantsTet) [self removeTetEffectView];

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
    if (!self.snowEffectView) return;
    [self.snowEffectView stopSnowing];
    [self.snowEffectView removeFromSuperview];
    self.snowEffectView = nil;
}

- (void)removeTetEffectView {
    if (!self.tetEffectView) return;
    [self.tetEffectView stopEffect];
    [self.tetEffectView removeFromSuperview];
    self.tetEffectView = nil;
}

- (void)pauseSeasonalEffects {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf pauseSeasonalEffects]; });
        return;
    }
    [self.snowEffectView pauseAnimation];
    [self.tetEffectView pauseAnimation];
}

- (void)resumeSeasonalEffects {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf resumeSeasonalEffects]; });
        return;
    }
    [self.snowEffectView resumeAnimation];
    [self.tetEffectView resumeAnimation];
}

- (void)handleAppDidEnterBackground:(NSNotification *)notification {
    [self pauseSeasonalEffects];
}

- (void)handleAppWillEnterForeground:(NSNotification *)notification {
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
    [[DOUIManager sharedInstance] removeLogView:self.homeLogPanel];
    [self.snowEffectView stopSnowing];
    [self.tetEffectView stopEffect];
}

- (void)setupStack
{
    UIStackView *stackView = [[UIStackView alloc] init];
    [stackView setAxis:UILayoutConstraintAxisVertical];
    [stackView setAlignment:UIStackViewAlignmentFill];
    [stackView setDistribution:UIStackViewDistributionFill];
    stackView.spacing = [DOGlobalAppearance isHomeButtonDevice] ? 12.0 : 16.0;
    [stackView setTranslatesAutoresizingMaskIntoConstraints:NO];
    [self.homeContainerView addSubview:stackView];

    UILayoutGuide *safeAreaGuide = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stackView.topAnchor constraintEqualToAnchor:safeAreaGuide.topAnchor constant:60.0],
        [stackView.bottomAnchor constraintLessThanOrEqualToAnchor:safeAreaGuide.bottomAnchor constant:-18.0],
    ]];

    if ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad) {
        NSLayoutConstraint *relativeWidthConstraint = [stackView.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.8];
        relativeWidthConstraint.priority = UILayoutPriorityDefaultHigh;
        NSLayoutConstraint *maxWidthConstraint = [stackView.widthAnchor constraintLessThanOrEqualToConstant:UI_IPAD_MAX_WIDTH];
        maxWidthConstraint.priority = UILayoutPriorityRequired;
        [NSLayoutConstraint activateConstraints:@[
            relativeWidthConstraint,
            maxWidthConstraint,
            [stackView.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        ]];
    } else {
        [NSLayoutConstraint activateConstraints:@[
            [stackView.leadingAnchor constraintEqualToAnchor:safeAreaGuide.leadingAnchor constant:22.0],
            [stackView.trailingAnchor constraintEqualToAnchor:safeAreaGuide.trailingAnchor constant:-22.0],
        ]];
    }

    DOEnvironmentManager *envManager = [DOEnvironmentManager sharedManager];

    // Header: WeLoveJB + iOS 15.0 - 18.7.1 ONLY (Credits_Made_By line removed per user request)
    NSString *supportLine = envManager.isAboveMaxSupportedIOSVersion ? @"Unsupported iOS (> 18.7.1)" : envManager.versionSupportString;
    DOHeaderView *headerView = [[DOHeaderView alloc] initWithImage:DOMakeBrandWordmarkImage() subtitles:@[
        [DOGlobalAppearance mainSubtitleString:supportLine],
    ]];
    [stackView addArrangedSubview:headerView];
    self.headerView = headerView;
    [DODesignSystem animateEntranceForView:headerView delay:0.0];

    // Sleek rounded Liquid Glass live log panel directly on Home
    NSString *themeKey = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"default";
    self.homeLogPanel = [[DOHomeLogPanelView alloc] initWithThemeKey:themeKey];
    [[DOUIManager sharedInstance] addLogView:self.homeLogPanel];
    [stackView addArrangedSubview:self.homeLogPanel];

    NSLayoutConstraint *logHeight = [self.homeLogPanel.heightAnchor constraintEqualToConstant:([DOGlobalAppearance isHomeButtonDevice] ? 128.0 : 170.0)];
    logHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        logHeight,
        [self.homeLogPanel.heightAnchor constraintGreaterThanOrEqualToConstant:104.0],
    ]];
    [DODesignSystem animateEntranceForView:self.homeLogPanel delay:0.05];

    // Home quick actions (Remove Jailbreak, Restart Userspace, Restart SpringBoard)
    __weak typeof(self) weakSelf = self;
    NSMutableArray<UIAction *> *menuActions = [NSMutableArray array];
    [menuActions addObject:[UIAction actionWithTitle:DOLocalizedString(@"Menu_Restart_SpringBoard_Title")
                                               image:[UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]]
                                          identifier:@"respring"
                                             handler:^(__kindof UIAction * _Nonnull action) {
        [weakSelf fadeToBlack:^{
            [[DOEnvironmentManager sharedManager] respring];
        }];
    }]];
    [menuActions addObject:[UIAction actionWithTitle:DOLocalizedString(@"Menu_Reboot_Userspace_Title")
                                               image:[UIImage systemImageNamed:@"arrow.clockwise.circle" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]]
                                          identifier:@"reboot-userspace"
                                             handler:^(__kindof UIAction * _Nonnull action) {
        [weakSelf fadeToBlack:^{
            [[DOEnvironmentManager sharedManager] rebootUserspace];
        }];
    }]];
    [menuActions addObject:[UIAction actionWithTitle:DOLocalizedString(@"Button_Remove_Jailbreak")
                                               image:[UIImage systemImageNamed:@"trash" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]]
                                          identifier:@"remove-jailbreak"
                                             handler:^(__kindof UIAction * _Nonnull action) {
        [weakSelf confirmRemoveJailbreak];
    }]];

    DOActionMenuView *actionView = [[DOActionMenuView alloc] initWithActions:menuActions delegate:self];
    [stackView addArrangedSubview:actionView];
    self.actionView = actionView;
    [DODesignSystem animateEntranceForView:actionView delay:0.09];

    UIView *buttonPlaceHolder = [[UIView alloc] init];
    [buttonPlaceHolder setTranslatesAutoresizingMaskIntoConstraints:NO];
    [stackView addArrangedSubview:buttonPlaceHolder];
    [NSLayoutConstraint activateConstraints:@[
        [buttonPlaceHolder.heightAnchor constraintEqualToConstant:58.0],
    ]];

    // Jailbreak Button
    BOOL isJailbroken = [envManager isJailbroken] || [envManager isJailbrokenWithOtherJailbreak];
    BOOL isAboveMax = [envManager isAboveMaxSupportedIOSVersion];
    BOOL isSupported = [envManager isSupported];
    NSString *jailbreakButtonTitle = [self jailbreakButtonTitle];
    UIImage *jailbreakButtonImage = (isSupported && !isAboveMax)
        ? [UIImage systemImageNamed:@"lock.open" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]]
        : [UIImage systemImageNamed:@"lock.slash" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]];

    self.jailbreakBtn = [[DOJailbreakButton alloc] initWithAction:[UIAction actionWithTitle:jailbreakButtonTitle image:jailbreakButtonImage identifier:@"jailbreak" handler:^(__kindof UIAction * _Nonnull action) {
        if (weakSelf.jailbreakStarted) {
            return;
        }

        if ([[DOEnvironmentManager sharedManager] isAboveMaxSupportedIOSVersion]) {
            [weakSelf showUnsupportedAboveMaxAlert];
            return;
        }

        if (![[DOEnvironmentManager sharedManager] isSupported]) {
            return;
        }

        if (otherJailbreakActived(false)) {
            UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Error") message:DOLocalizedString(@"Your device currently has another jailbreak activated, please reboot device.") preferredStyle:UIAlertControllerStyleAlert];
            UIAlertAction *closeAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil];
            [alertController addAction:closeAction];
            [weakSelf presentViewController:alertController animated:YES completion:nil];
            return;
        }

        [weakSelf presentJailbreakModePicker];
    }]];
    // Anchor expanded log sheet directly below the Home rounded log panel so both log views show live output together.
    self.jailbreakBtn.expandedTopReferenceView = self.homeLogPanel;
    // Keep button tappable when iOS > 18.7.1 so the user receives the exact unsupported message.
    self.jailbreakBtn.enabled = isAboveMax || (!isJailbroken && isSupported);

    [self.homeContainerView addSubview:self.jailbreakBtn];
    [NSLayoutConstraint activateConstraints:(self.jailbreakButtonConstraints = @[
        [self.jailbreakBtn.leadingAnchor constraintEqualToAnchor:stackView.leadingAnchor],
        [self.jailbreakBtn.trailingAnchor constraintEqualToAnchor:stackView.trailingAnchor],
        [self.jailbreakBtn.heightAnchor constraintEqualToAnchor:buttonPlaceHolder.heightAnchor],
        [self.jailbreakBtn.centerYAnchor constraintEqualToAnchor:buttonPlaceHolder.centerYAnchor],
    ])];
    [DODesignSystem animateEntranceForView:self.jailbreakBtn delay:0.13];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.1 * NSEC_PER_SEC), dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        if ([[DOUIManager sharedInstance] environmentUpdateAvailable]) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self setupUpdateAvailable:YES]; });
        } else if ([[DOUIManager sharedInstance] isUpdateAvailable]) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self setupUpdateAvailable:NO]; });
        }
    });
}

#pragma mark - Left Slide-Out Drawer

- (void)setupDrawer
{
    NSString *themeKey = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"default";

    // Top-left animated 3-bar hamburger button
    self.drawerButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.drawerButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightSemibold];
    [self.drawerButton setImage:[UIImage systemImageNamed:@"line.3.horizontal" withConfiguration:cfg] forState:UIControlStateNormal];
    self.drawerButton.tintColor = [UIColor whiteColor];
    self.drawerButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    self.drawerButton.layer.cornerRadius = 12.0;
    self.drawerButton.layer.cornerCurve = kCACornerCurveContinuous;
    self.drawerButton.layer.borderWidth = 0.5;
    self.drawerButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.25].CGColor;
    self.drawerButton.accessibilityLabel = @"Menu";
    [self.drawerButton addTarget:self action:@selector(toggleDrawer) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.drawerButton];

    UIScreenEdgePanGestureRecognizer *edgePan = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleEdgePan:)];
    edgePan.edges = UIRectEdgeLeft;
    [self.view addGestureRecognizer:edgePan];

    // Dimmed backdrop when drawer is open
    self.drawerDimView = [[UIView alloc] init];
    self.drawerDimView.translatesAutoresizingMaskIntoConstraints = NO;
    self.drawerDimView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    self.drawerDimView.alpha = 0.0;
    self.drawerDimView.hidden = YES;
    UITapGestureRecognizer *dismissTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(closeDrawer)];
    [self.drawerDimView addGestureRecognizer:dismissTap];
    UISwipeGestureRecognizer *swipeLeft = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(closeDrawer)];
    swipeLeft.direction = UISwipeGestureRecognizerDirectionLeft;
    [self.drawerDimView addGestureRecognizer:swipeLeft];
    [self.view addSubview:self.drawerDimView];

    CGFloat drawerWidth = 250.0;
    self.drawerPanel = [[DOLiquidGlassView alloc] initWithFrame:CGRectZero theme:themeKey style:DOLiquidGlassStyleCard];
    self.drawerPanel.translatesAutoresizingMaskIntoConstraints = NO;
    self.drawerPanel.layer.cornerRadius = 26.0;
    self.drawerPanel.layer.maskedCorners = kCALayerMaxXMinYCorner | kCALayerMaxXMaxYCorner;
    self.drawerPanel.clipsToBounds = YES;
    UISwipeGestureRecognizer *panelSwipeLeft = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(closeDrawer)];
    panelSwipeLeft.direction = UISwipeGestureRecognizerDirectionLeft;
    [self.drawerPanel addGestureRecognizer:panelSwipeLeft];
    [self.view addSubview:self.drawerPanel];

    UILabel *drawerTitle = [[UILabel alloc] init];
    drawerTitle.translatesAutoresizingMaskIntoConstraints = NO;
    drawerTitle.text = @"WeLoveJB";
    drawerTitle.textColor = [UIColor whiteColor];
    drawerTitle.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleTitle2 weight:UIFontWeightHeavy maximumPointSize:28];
    [self.drawerPanel addSubview:drawerTitle];

    UILabel *drawerSubtitle = [[UILabel alloc] init];
    drawerSubtitle.translatesAutoresizingMaskIntoConstraints = NO;
    drawerSubtitle.text = @"iOS 15.0 - 18.7.1";
    drawerSubtitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    drawerSubtitle.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleCaption1 weight:UIFontWeightMedium maximumPointSize:15];
    [self.drawerPanel addSubview:drawerSubtitle];

    NSArray<NSDictionary *> *tabDefs = @[
        @{@"title": DOLocalizedString(@"Tab_Home"), @"icon": @"house.fill", @"tag": @(DOMainTabHome)},
        @{@"title": DOLocalizedString(@"Tab_Settings"), @"icon": @"gearshape.fill", @"tag": @(DOMainTabSettings)},
        @{@"title": DOLocalizedString(@"Tab_Install_IPA"), @"icon": @"plus.app.fill", @"tag": @(DOMainTabInstallIPA)},
        @{@"title": DOLocalizedString(@"Tab_Credits"), @"icon": @"info.circle.fill", @"tag": @(DOMainTabCredits)},
    ];

    UIStackView *tabStack = [[UIStackView alloc] init];
    tabStack.translatesAutoresizingMaskIntoConstraints = NO;
    tabStack.axis = UILayoutConstraintAxisVertical;
    tabStack.spacing = 10.0;
    [self.drawerPanel addSubview:tabStack];

    NSMutableArray<UIButton *> *buttons = [NSMutableArray new];
    for (NSDictionary *def in tabDefs) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        btn.tag = [def[@"tag"] integerValue];
        btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        UIButtonConfiguration *bcfg = [UIButtonConfiguration plainButtonConfiguration];
        bcfg.title = def[@"title"];
        bcfg.image = [UIImage systemImageNamed:def[@"icon"]];
        bcfg.imagePadding = 12.0;
        bcfg.baseForegroundColor = [UIColor whiteColor];
        bcfg.contentInsets = NSDirectionalEdgeInsetsMake(12.0, 14.0, 12.0, 14.0);
        btn.configuration = bcfg;
        btn.layer.cornerRadius = 14.0;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        [btn addTarget:self action:@selector(drawerTabTapped:) forControlEvents:UIControlEventTouchUpInside];
        [tabStack addArrangedSubview:btn];
        [buttons addObject:btn];
    }
    self.drawerTabButtons = buttons;

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.drawerLeadingConstraint = [self.drawerPanel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:-drawerWidth - 20.0];

    [NSLayoutConstraint activateConstraints:@[
        [self.drawerButton.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:18.0],
        [self.drawerButton.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8.0],
        [self.drawerButton.widthAnchor constraintEqualToConstant:44.0],
        [self.drawerButton.heightAnchor constraintEqualToConstant:44.0],

        [self.drawerDimView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.drawerDimView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.drawerDimView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.drawerDimView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        self.drawerLeadingConstraint,
        [self.drawerPanel.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.drawerPanel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.drawerPanel.widthAnchor constraintEqualToConstant:drawerWidth],

        [drawerTitle.topAnchor constraintEqualToAnchor:safe.topAnchor constant:24.0],
        [drawerTitle.leadingAnchor constraintEqualToAnchor:self.drawerPanel.leadingAnchor constant:20.0],
        [drawerTitle.trailingAnchor constraintEqualToAnchor:self.drawerPanel.trailingAnchor constant:-20.0],

        [drawerSubtitle.topAnchor constraintEqualToAnchor:drawerTitle.bottomAnchor constant:4.0],
        [drawerSubtitle.leadingAnchor constraintEqualToAnchor:drawerTitle.leadingAnchor],

        [tabStack.topAnchor constraintEqualToAnchor:drawerSubtitle.bottomAnchor constant:26.0],
        [tabStack.leadingAnchor constraintEqualToAnchor:self.drawerPanel.leadingAnchor constant:14.0],
        [tabStack.trailingAnchor constraintEqualToAnchor:self.drawerPanel.trailingAnchor constant:-14.0],
    ]];

    [self updateDrawerTabHighlight];
}

- (void)handleEdgePan:(UIScreenEdgePanGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan && !self.drawerOpen && !self.jailbreakStarted) {
        [self openDrawer];
    }
}

- (void)toggleDrawer {
    if (self.drawerOpen) [self closeDrawer];
    else [self openDrawer];
}

- (void)openDrawer {
    self.drawerOpen = YES;
    self.drawerDimView.hidden = NO;
    [self.view bringSubviewToFront:self.drawerDimView];
    [self.view bringSubviewToFront:self.drawerPanel];
    self.drawerLeadingConstraint.constant = 0.0;
    [DODesignSystem animateWithSpringDuration:0.35 animations:^{
        self.drawerDimView.alpha = 1.0;
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)closeDrawer {
    if (!self.drawerOpen) return;
    self.drawerOpen = NO;
    self.drawerLeadingConstraint.constant = -270.0;
    [DODesignSystem animateWithSpringDuration:0.3 animations:^{
        self.drawerDimView.alpha = 0.0;
        [self.view layoutIfNeeded];
    } completion:^(BOOL finished) {
        if (!self.drawerOpen) {
            self.drawerDimView.hidden = YES;
        }
    }];
}

- (void)drawerTabTapped:(UIButton *)sender {
    DOMainTab tab = (DOMainTab)sender.tag;
    [self selectTab:tab];
    [self closeDrawer];
}

- (void)updateDrawerTabHighlight {
    for (UIButton *btn in self.drawerTabButtons) {
        BOOL selected = ((DOMainTab)btn.tag == self.currentTab);
        btn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:selected ? 0.22 : 0.04];
    }
}

- (void)selectTab:(DOMainTab)tab {
    if (self.currentTab == tab && (tab == DOMainTabHome || self.activeChildVC != nil)) {
        return;
    }
    self.currentTab = tab;
    [self updateDrawerTabHighlight];

    if (tab == DOMainTabHome) {
        self.homeContainerView.hidden = NO;
        self.tabContentView.hidden = YES;
        [self.view bringSubviewToFront:self.drawerButton];
        return;
    }

    UIViewController *targetVC = nil;
    if (tab == DOMainTabSettings) {
        if (!self.settingsVC) self.settingsVC = [[DOSettingsController alloc] init];
        targetVC = self.settingsVC;
    } else if (tab == DOMainTabInstallIPA) {
        if (!self.ipaInstallerVC) self.ipaInstallerVC = [[DOIPAInstallerViewController alloc] init];
        targetVC = self.ipaInstallerVC;
    } else if (tab == DOMainTabCredits) {
        if (!self.creditsVC) self.creditsVC = [[DOCreditsViewController alloc] init];
        targetVC = self.creditsVC;
    }

    if (self.activeChildVC && self.activeChildVC != targetVC) {
        [self.activeChildVC willMoveToParentViewController:nil];
        [self.activeChildVC.view removeFromSuperview];
        [self.activeChildVC removeFromParentViewController];
    }

    self.homeContainerView.hidden = YES;
    self.tabContentView.hidden = NO;

    if (targetVC && self.activeChildVC != targetVC) {
        [self addChildViewController:targetVC];
        targetVC.view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.tabContentView addSubview:targetVC.view];
        CGFloat topInset = (tab == DOMainTabInstallIPA) ? 0.0 : 54.0;
        [NSLayoutConstraint activateConstraints:@[
            [targetVC.view.leadingAnchor constraintEqualToAnchor:self.tabContentView.leadingAnchor],
            [targetVC.view.trailingAnchor constraintEqualToAnchor:self.tabContentView.trailingAnchor],
            [targetVC.view.topAnchor constraintEqualToAnchor:self.tabContentView.safeAreaLayoutGuide.topAnchor constant:topInset],
            [targetVC.view.bottomAnchor constraintEqualToAnchor:self.tabContentView.bottomAnchor],
        ]];
        [targetVC didMoveToParentViewController:self];
        self.activeChildVC = targetVC;
    }

    if (tab == DOMainTabInstallIPA) {
        [self.ipaInstallerVC reloadInstalledApps];
    }
    [self.view bringSubviewToFront:self.drawerButton];
}

#pragma mark - Mode Picker & Jailbreak Flow

- (void)showUnsupportedAboveMaxAlert {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Unsupported")
                                                                   message:DOUnsupportedIOSAboveMaxMessage
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentJailbreakModePicker {
    if (self.modePickerOverlay) return;

    UIView *overlay = [[UIView alloc] init];
    overlay.translatesAutoresizingMaskIntoConstraints = NO;
    overlay.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.62];
    overlay.alpha = 0.0;
    [self.view addSubview:overlay];

    NSString *themeKey = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"default";
    DOLiquidGlassView *card = [[DOLiquidGlassView alloc] initWithFrame:CGRectZero theme:themeKey style:DOLiquidGlassStyleCard];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.clipsToBounds = YES;
    [overlay addSubview:card];

    __weak typeof(self) weakSelf = self;
    DOJailbreakModePickerView *picker = [[DOJailbreakModePickerView alloc] initWithCallback:^(DOJailbreakMode mode) {
        [weakSelf dismissModePickerWithCompletion:^{
            // Transient selection: NEVER saved to preferences.
            [DOEnvironmentManager sharedManager].selectedJailbreakMode = mode;
            [[DOUIManager sharedInstance] sendLog:[NSString stringWithFormat:@"Selected mode: %@", mode == DOJailbreakModeRootless ? @"Rootless" : @"RootHide"] debug:NO];
            [weakSelf beginJailbreakFlow];
        }];
    }];
    picker.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:picker];

    UIButton *cancelBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    cancelBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [cancelBtn setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    cancelBtn.tintColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    [cancelBtn addTarget:self action:@selector(cancelModePicker) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:cancelBtn];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [overlay.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [overlay.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [overlay.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [overlay.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [card.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:overlay.centerYAnchor],
        [card.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:20.0],
        [card.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-20.0],
        [card.widthAnchor constraintEqualToConstant:350.0],
        [card.heightAnchor constraintEqualToConstant:430.0],

        [picker.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [picker.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [picker.topAnchor constraintEqualToAnchor:card.topAnchor],
        [picker.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],

        [cancelBtn.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [cancelBtn.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12.0],
        [cancelBtn.widthAnchor constraintEqualToConstant:32.0],
        [cancelBtn.heightAnchor constraintEqualToConstant:32.0],
    ]];

    self.modePickerOverlay = overlay;
    self.modePickerView = picker;

    [DODesignSystem animateWithSpringDuration:0.3 animations:^{
        overlay.alpha = 1.0;
    } completion:nil];
}

- (void)cancelModePicker {
    [self dismissModePickerWithCompletion:nil];
}

- (void)dismissModePickerWithCompletion:(void (^)(void))completion {
    UIView *overlay = self.modePickerOverlay;
    self.modePickerOverlay = nil;
    self.modePickerView = nil;
    if (!overlay) {
        if (completion) completion();
        return;
    }
    [UIView animateWithDuration:0.2 animations:^{
        overlay.alpha = 0.0;
    } completion:^(BOOL finished) {
        [overlay removeFromSuperview];
        if (completion) completion();
    }];
}

- (NSString *)jailbreakButtonTitle
{
    DOEnvironmentManager *env = [DOEnvironmentManager sharedManager];
    BOOL isJailbroken = [env isJailbroken];
    BOOL isSupported = [env isSupported];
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
    [DODesignSystem animateWithSpringDuration:0.5 animations:^{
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
        if (self.jailbreakStarted) return;
        DOEnvironmentManager *envManager = [DOEnvironmentManager sharedManager];
        if (envManager.isInstalledThroughTrollStore || envManager.isJailbroken) {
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
                    if (envManager.isJailbroken) {
                        [envManager reboot];
                        return;
                    }
                    if (gSystemInfo.jailbreakInfo.rootPath) {
                        free(gSystemInfo.jailbreakInfo.rootPath);
                        gSystemInfo.jailbreakInfo.rootPath = NULL;
                        [envManager locateJailbreakRoot];
                    }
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
            UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Respring_Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) { exit(0); }];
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
            } else if (error && !showLogs) {
                UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Log_Error") message:[self displayMessageForError:error] preferredStyle:UIAlertControllerStyleAlert];
                UIAlertAction *closeAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil];
                [alertController addAction:closeAction];
                [self presentViewController:alertController animated:YES completion:nil];
            } else if (didRemove) {
                UIAlertController *alertController = [UIAlertController alertControllerWithTitle:DOLocalizedString(@"Removed_Jailbreak_Alert_Title") message:DOLocalizedString(@"Removed_Jailbreak_Alert_Message") preferredStyle:UIAlertControllerStyleAlert];
                UIAlertAction *closeAction = [UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) { exit(0); }];
                [alertController addAction:closeAction];
                [self presentViewController:alertController animated:YES completion:nil];
            } else {
                [[DOUIManager sharedInstance] completeJailbreak];
                [self fadeToBlack:^{
                    [jailbreaker finalize];
                }];
            }
        });
        [self.jailbreakBtn unlockMutex];
    });
}

- (void)setupUpdateAvailable:(BOOL)environmentUpdate
{
    if (self.jailbreakBtn.didExpand) return;

    NSString *title = environmentUpdate ? DOLocalizedString(@"Button_Update_Environment") : DOLocalizedString(@"Button_Update_Available");
    NSString *releaseFrom = [[DOUIManager sharedInstance] getLaunchedReleaseTag];
    NSString *releaseTo = [[DOUIManager sharedInstance] getLatestReleaseTag];

    if (environmentUpdate) {
        releaseFrom = [[DOEnvironmentManager sharedManager] jailbrokenVersionRootHide];
        releaseTo = [[DOUIManager sharedInstance] getLaunchedReleaseTag];
    }

    self.updateButton = [DOActionMenuButton buttonWithAction:[UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"arrow.down.circle" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]] identifier:@"update-available" handler:^(__kindof UIAction * _Nonnull action) {
        if (self.navigationController.topViewController != self) return;
        [self.navigationController pushViewController:[[DOUpdateViewController alloc] initFromTag:releaseFrom toTag:releaseTo] animated:YES];
    }] chevron:NO];

    self.updateButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.homeContainerView addSubview:self.updateButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.updateButton.centerXAnchor constraintEqualToAnchor:self.homeContainerView.centerXAnchor],
        [self.updateButton.heightAnchor constraintEqualToConstant:UI_MIN_TOUCH_TARGET],
        [self.updateButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.homeContainerView.safeAreaLayoutGuide.leadingAnchor constant:20],
        [self.updateButton.trailingAnchor constraintLessThanOrEqualToAnchor:self.homeContainerView.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [self.updateButton.bottomAnchor constraintEqualToAnchor:self.jailbreakBtn.topAnchor constant:-10],
    ]];

    [self.updateButton setTransform:CGAffineTransformMakeTranslation(0, 25)];
    [self.updateButton setAlpha:0];
    [DODesignSystem animateWithSpring:^{
        [self.updateButton setTransform:CGAffineTransformIdentity];
        [self.updateButton setAlpha:1];
    }];
}

- (void)fadeToBlack:(void (^)(void))completion
{
    static bool didFade = false;
    if (didFade) return;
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

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (BOOL)prefersStatusBarHidden { return self.hideStatusBar; }
- (BOOL)prefersHomeIndicatorAutoHidden { return self.hideHomeIndicator; }

- (void)setHideStatusBar:(BOOL)hideStatusBar {
    _hideStatusBar = hideStatusBar;
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)setHideHomeIndicator:(BOOL)hideHomeIndicator {
    _hideHomeIndicator = hideHomeIndicator;
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
}

@end
