//
//  DOJailbreakButton.m
//  WeLoveJB
//
//  Created by tomt000 on 13/01/2024.
//

#import "DOJailbreakButton.h"
#import "DODoubleHelixIndicator.h"
#import "DOUIManager.h"
#import "DOPreferenceManager.h"
#import "DOGlobalAppearance.h"
#import "DOThemeManager.h"
#import "DODesignSystem.h"
#import "DOLiquidGlassView.h"
#import "DOEnvironmentManager.h"

@interface DOJailbreakButton ()
@property (nonatomic, strong) DOLiquidGlassView *glassView;
@end

@implementation DOJailbreakButton

- (instancetype)initWithAction:(UIAction *)actions {
    if (self = [super init])
    {
        DOTheme *theme = [[DOThemeManager sharedInstance] enabledTheme];
        if ([DODesignSystem isSeasonalThemeKey:theme.key]) {
            [DODesignSystem applyLiquidGlassEffectToView:self themeKey:theme.key style:DOLiquidGlassStyleButton];
            self.backgroundColor = [UIColor clearColor];
            DOLiquidGlassView *glassView = [[DOLiquidGlassView alloc] initWithFrame:self.bounds theme:theme.key style:DOLiquidGlassStyleButton];
            glassView.translatesAutoresizingMaskIntoConstraints = NO;
            glassView.userInteractionEnabled = NO;
            glassView.isAccessibilityElement = NO;
            glassView.accessibilityElementsHidden = YES;
            glassView.layer.borderWidth = 0.0;
            glassView.layer.shadowOpacity = 0.0;
            self.glassView = glassView;
            [self insertSubview:glassView atIndex:0];
            [NSLayoutConstraint activateConstraints:@[
                [glassView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
                [glassView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
                [glassView.topAnchor constraintEqualToAnchor:self.topAnchor],
                [glassView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            ]];
        } else {
            self.backgroundColor = [DOThemeManager menuColorWithAlpha:0.82];
            self.layer.cornerRadius = [DODesignSystem cornerRadiusMedium];
            self.layer.masksToBounds = YES;
            self.layer.cornerCurve = kCACornerCurveContinuous;
        }

        self.translatesAutoresizingMaskIntoConstraints = NO;

        self.button = [DOActionMenuButton buttonWithAction:actions chevron:NO];
        [self.button setContentHorizontalAlignment:UIControlContentHorizontalAlignmentCenter];
        self.button.alpha = 0.92;
        self.button.accessibilityLabel = actions.title;
        self.button.accessibilityHint = DOLocalizedString(@"Hint_Jailbreak_Button");
        self.button.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:self.button];

        [NSLayoutConstraint activateConstraints:@[
            [self.button.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [self.button.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [self.button.topAnchor constraintEqualToAnchor:self.topAnchor],
            [self.button.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        ]];
    }
    return self;
}

- (void)expandButton:(NSArray<NSLayoutConstraint *> *)constraints
{
    if (self.didExpand)
        return;

    // Hold the mutex until the user selects RootHide/Rootless and taps Continue.
    [self lockMutex];

    self.didExpand = TRUE;

    self.clipsToBounds = YES;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 0.0;
    self.layer.shadowOpacity = 0.0;
    self.layer.shadowPath = nil;
    self.layer.cornerRadius = 26.0;
    self.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    if (self.glassView) {
        self.glassView.style = DOLiquidGlassStyleBackground;
        self.backgroundColor = [UIColor colorWithWhite:0.04 alpha:0.32];
    }

    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    BOOL animated = [DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled];
    BOOL removeJailbreak = [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:@"removeJailbreakEnabled" fallback:NO];

    // Commit the button's starting frame before swapping constraints so Auto Layout
    // animates smoothly from 60pt up to the expanded sheet without constraint conflicts.
    [window layoutIfNeeded];

    [NSLayoutConstraint deactivateConstraints:constraints];

    NSLayoutConstraint *topConstraint;
    UIView *referenceView = self.expandedTopReferenceView;
    if (referenceView && referenceView.window == window) {
        topConstraint = [self.topAnchor constraintEqualToAnchor:referenceView.bottomAnchor constant:16.0];
    } else {
        topConstraint = [self.topAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.topAnchor constant:120.0];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.leadingAnchor constraintEqualToAnchor:window.leadingAnchor],
        [self.trailingAnchor constraintEqualToAnchor:window.trailingAnchor],
        topConstraint,
        [self.bottomAnchor constraintEqualToAnchor:window.bottomAnchor constant:100]
    ]];

    [self setupLog];
    if (!removeJailbreak) {
        self.logView.hidden = YES;
        [self setupJailbreakModePicker];
    }

    [self.button setUserInteractionEnabled:NO];

    if (animated) {
        [UIView animateWithDuration:0.2 animations:^{
            [self.button setAlpha:0.0];
        }];
    } else {
        [self.button setAlpha:0.0];
    }
    [DODesignSystem animateWithSpringDuration:0.75 animations:^{
        [window layoutIfNeeded];
        self.alpha = 1.0;
        [self.button setAlpha:0.0];
    } completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.25 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [self setupTitle];
    });

    if (removeJailbreak) {
        [self unlockMutex];
    }
}

- (void)setupLog
{
    if ([[DOUIManager sharedInstance] isDebug])
        self.logView = [[DODebugLogView alloc] init];
    else
        self.logView = [[DOLyricsLogView alloc] init];

    [[DOUIManager sharedInstance] setLogView:self.logView];

    self.logView.translatesAutoresizingMaskIntoConstraints = NO;
    self.logView.clipsToBounds = YES;
    [self addSubview:self.logView];

    [NSLayoutConstraint activateConstraints:@[
        [self.logView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.logView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.logView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.logView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-100.0]
    ]];
}

- (void)setupJailbreakModePicker
{
    __block BOOL didContinue = NO;
    __weak typeof(self) weakSelf = self;
    self.modePickerView = [[DOJailbreakModePickerView alloc] initWithCallback:^(DOJailbreakMode mode) {
        if (didContinue) {
            return;
        }
        didContinue = YES;
        // Transient selection: NEVER persisted to preferences.
        [DOEnvironmentManager sharedManager].selectedJailbreakMode = mode;
        [[DOUIManager sharedInstance] sendLog:[NSString stringWithFormat:@"Selected mode: %@", mode == DOJailbreakModeRootless ? @"Rootless" : @"RootHide"] debug:NO];

        UIView *picker = weakSelf.modePickerView;
        weakSelf.logView.hidden = NO;
        weakSelf.logView.alpha = 0.0;
        if ([DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled]) {
            [UIView animateWithDuration:0.25 animations:^{
                picker.alpha = 0.0;
                weakSelf.logView.alpha = 1.0;
            } completion:^(BOOL finished) {
                [picker removeFromSuperview];
                weakSelf.modePickerView = nil;
                [weakSelf unlockMutex];
            }];
        } else {
            [picker removeFromSuperview];
            weakSelf.modePickerView = nil;
            weakSelf.logView.alpha = 1.0;
            [weakSelf unlockMutex];
        }
    }];

    self.modePickerView.translatesAutoresizingMaskIntoConstraints = NO;
    self.modePickerView.clipsToBounds = YES;
    self.modePickerView.alpha = 0.0;
    [self addSubview:self.modePickerView];

    [NSLayoutConstraint activateConstraints:@[
        [self.modePickerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.modePickerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.modePickerView.topAnchor constraintEqualToAnchor:self.topAnchor constant:56.0],
        [self.modePickerView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-100.0]
    ]];

    if ([DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled]) {
        [UIView animateWithDuration:0.25 delay:0.25 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            self.modePickerView.alpha = 1.0;
        } completion:nil];
    } else {
        self.modePickerView.alpha = 1.0;
    }
}

- (void)setupTitle
{
    BOOL removeJailbreak = [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:@"removeJailbreakEnabled" fallback:NO];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    titleLabel.text = removeJailbreak ? DOLocalizedString(@"Removing Jailbreak") : DOLocalizedString(@"Status_Title_Jailbreaking");
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleHeadline weight:UIFontWeightRegular maximumPointSize:28];
    titleLabel.adjustsFontForContentSizeCategory = YES;
    titleLabel.numberOfLines = 0;
    titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.alpha = 0.0;
    [self addSubview:titleLabel];

    [NSLayoutConstraint activateConstraints:@[
        [titleLabel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:20],
        [titleLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:56],
        [titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-20],
    ]];

    if ([DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled]) {
        [UIView animateWithDuration:0.2 animations:^{
            titleLabel.alpha = 1.0;
        }];
    } else {
        titleLabel.alpha = 1.0;
    }

    DODoubleHelixIndicator *indicator = [[DODoubleHelixIndicator alloc] init];
    [self addSubview:indicator];
    indicator.translatesAutoresizingMaskIntoConstraints = NO;

    [NSLayoutConstraint activateConstraints:@[
        [indicator.trailingAnchor constraintEqualToAnchor:titleLabel.leadingAnchor constant:-10],
        [indicator.centerYAnchor constraintEqualToAnchor:titleLabel.centerYAnchor],
        [indicator.widthAnchor constraintEqualToConstant:30],
        [indicator.heightAnchor constraintEqualToConstant:12],
    ]];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [DODesignSystem updateGlassShadowPathForView:self];
}

- (void)setEnabled:(BOOL)enabled
{
    self.button.userInteractionEnabled = enabled;
    if (enabled) {
        self.alpha = 0.90;
    } else {
        self.alpha = 0.58;
    }
}

- (BOOL)isEnabled
{
    return self.button.userInteractionEnabled;
}

#pragma mark - Mutex

- (void)lockMutex
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pthread_mutex_init(&self->_canStartJailbreak, NULL);
    });
    pthread_mutex_lock(&self->_canStartJailbreak);
}

- (void)unlockMutex
{
    pthread_mutex_unlock(&self->_canStartJailbreak);
}

@end
