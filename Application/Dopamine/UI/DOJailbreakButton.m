//
//  DOJailbreakButton.m
//  Dopamine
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

@implementation DOJailbreakButton

- (instancetype)initWithAction:(UIAction *)actions {
    if (self = [super init])
    {
        // Apply liquid glass effect
        DOTheme *theme = [[DOThemeManager sharedInstance] enabledTheme];
        if ([DODesignSystem isSeasonalThemeKey:theme.key]) {
            [DODesignSystem applyLiquidGlassEffectToView:self themeKey:theme.key style:DOLiquidGlassStyleButton];
            DOLiquidGlassView *glassView = [[DOLiquidGlassView alloc] initWithFrame:self.bounds theme:theme.key style:DOLiquidGlassStyleButton];
            glassView.userInteractionEnabled = NO;
            glassView.isAccessibilityElement = NO;
            glassView.accessibilityElementsHidden = YES;
            glassView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            glassView.layer.borderWidth = 0.0;
            glassView.layer.shadowOpacity = 0.0;
            [self insertSubview:glassView atIndex:0];
        } else {
            self.backgroundColor = [DOThemeManager menuColorWithAlpha:1.0];
            self.layer.cornerRadius = [DODesignSystem cornerRadiusMedium];
            self.layer.masksToBounds = YES;
            self.layer.cornerCurve = kCACornerCurveContinuous;
        }

        self.translatesAutoresizingMaskIntoConstraints = NO;

        self.button = [DOActionMenuButton buttonWithAction:actions chevron:NO];
        [self.button setContentHorizontalAlignment:UIControlContentHorizontalAlignmentCenter];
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

    //We're doing some setup, let's lock the mutex
    [self lockMutex];
        
    self.didExpand = TRUE;

    // Clip all expanded log/picker subviews to the rounded container while
    // animating from the button height up to the full panel.
    self.clipsToBounds = YES;
    self.layer.masksToBounds = YES;
    self.layer.shadowOpacity = 0.0;
    self.layer.shadowPath = nil;

    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    BOOL animated = [DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled];
    BOOL removeJailbreak = [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:@"removeJailbreakEnabled" fallback:NO];

    [self setupLog];
    [self setupPackageManagerPicker];
    
    [NSLayoutConstraint deactivateConstraints:constraints];

    // Anchor the expanded view to the existing header instead of guessing
    // the position from the window height. This works on home-button phones,
    // notched phones and iPad.
    NSLayoutConstraint *topConstraint;
    UIView *referenceView = self.expandedTopReferenceView;
    if (referenceView && referenceView.window == window) {
        topConstraint = [self.topAnchor constraintEqualToAnchor:referenceView.bottomAnchor constant:34.0];
    } else {
        topConstraint = [self.topAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.topAnchor constant:120.0];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.leadingAnchor constraintEqualToAnchor:window.leadingAnchor],
        [self.trailingAnchor constraintEqualToAnchor:window.trailingAnchor],
        topConstraint,
        [self.bottomAnchor constraintEqualToAnchor:window.bottomAnchor constant:100] // slightly out of the screen to hide corners on i8
    ]];
    
    [self.button setUserInteractionEnabled:NO];

    if (animated) {
        [UIView animateWithDuration: 0.2 animations:^{ [self.button setAlpha:0.0]; }];
    } else {
        [self.button setAlpha:0.0];
    }
    [DODesignSystem animateWithSpringDuration:0.75 animations:^{
        [window layoutIfNeeded];
        [self.button setAlpha:0.0];
    } completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.25 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [self setupTitle];
    });

    if (removeJailbreak) {
        // Direct removal does not need package manager selection; unlock now.
        [self unlockMutex];
    }
    else if ([[DOUIManager sharedInstance] enabledPackageManagerKeys].count > 0)
    {
        //we can start, unlock the mutex
        [self unlockMutex];
    }

}

- (void)setupLog
{
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];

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
        [self.logView.bottomAnchor constraintEqualToAnchor:window.bottomAnchor constant:0]
    ]];

    [window layoutIfNeeded];
}

- (void)setupPackageManagerPicker
{
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];

    BOOL removeJailbreak = [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:@"removeJailbreakEnabled" fallback:NO];
    if (removeJailbreak || [[DOUIManager sharedInstance] enabledPackageManagerKeys].count > 0)
        return;

    __block BOOL didContinue = NO;
    self.pkgManagerPickerView = [[DOPkgManagerPickerView alloc] initWithCallback:^(BOOL success) {
        // Adapter guard: a second tap must not run the callback or unlock the mutex twice.
        if (didContinue) {
            return;
        }
        didContinue = YES;
        [self.pkgManagerPickerView removeFromSuperview];
        self.logView.hidden = NO;
        [self unlockMutex];
    }];

    self.pkgManagerPickerView.translatesAutoresizingMaskIntoConstraints = NO;
    self.pkgManagerPickerView.clipsToBounds = YES;
    self.pkgManagerPickerView.alpha = 0.0;

    [self addSubview:self.pkgManagerPickerView];

    [NSLayoutConstraint activateConstraints:@[
        [self.pkgManagerPickerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.pkgManagerPickerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.pkgManagerPickerView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.pkgManagerPickerView.bottomAnchor constraintEqualToAnchor:window.bottomAnchor constant:0]
    ]];
    
    if ([DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled]) {
        [UIView animateWithDuration:0.25 delay:0.25 options: UIViewAnimationOptionCurveEaseInOut animations:^{
            self.pkgManagerPickerView.alpha = 1.0;
        } completion:nil];
    } else {
        self.pkgManagerPickerView.alpha = 1.0;
    }

    [window layoutIfNeeded];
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
    // Create or refresh the shadow path only after layout gives valid bounds.
    [DODesignSystem updateGlassShadowPathForView:self];
}

- (void)setEnabled:(BOOL)enabled
{
    self.button.userInteractionEnabled = enabled;
    if (enabled) {
        self.alpha = 1.0;
    } else {
        self.alpha = 0.7;
    }
}

- (BOOL)isEnabled
{
    return self.button.userInteractionEnabled;
}

#pragma mark - Mutex

-(void)lockMutex
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pthread_mutex_init(&self->_canStartJailbreak, NULL);
    });
    pthread_mutex_lock(&self->_canStartJailbreak);
}

-(void)unlockMutex
{
    pthread_mutex_unlock(&self->_canStartJailbreak);
}

@end
