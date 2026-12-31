//
//  DOJailbreakModePickerView.m
//  WeLoveJB
//

#import "DOJailbreakModePickerView.h"
#import "DOUIManager.h"
#import "DOActionMenuButton.h"
#import "DOGlobalAppearance.h"
#import "DODesignSystem.h"
#import "DOLiquidGlassView.h"
#import "DOThemeManager.h"

@interface DOJailbreakModePickerView ()

@property (nonatomic, strong) UIControl *rootHideCard;
@property (nonatomic, strong) UIControl *rootlessCard;
@property (nonatomic, strong) UIImageView *rootHideCheck;
@property (nonatomic, strong) UIImageView *rootlessCheck;
@property (nonatomic, strong) DOActionMenuButton *continueAction;
@property (nonatomic, assign) BOOL hasSelection;
@property (nonatomic, assign) DOJailbreakMode selectedMode;
@property (nonatomic, copy) void (^completionCallback)(DOJailbreakMode mode);
@property (nonatomic, assign) BOOL didContinue;

@end

@implementation DOJailbreakModePickerView

- (instancetype)initWithCallback:(void (^)(DOJailbreakMode mode))callback
{
    self = [super init];
    if (self) {
        self.clipsToBounds = YES;
        self.layer.masksToBounds = YES;
        _completionCallback = [callback copy];
        _hasSelection = NO;
        _selectedMode = DOJailbreakModeRootHide;

        NSString *themeKey = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"default";

        UILabel *title = [[UILabel alloc] init];
        title.text = DOLocalizedString(@"Status_Title_Select_Jailbreak_Mode");
        title.textColor = [UIColor whiteColor];
        title.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleTitle2 weight:UIFontWeightSemibold maximumPointSize:30];
        title.adjustsFontForContentSizeCategory = YES;
        title.numberOfLines = 0;
        title.textAlignment = NSTextAlignmentCenter;
        title.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:title];

        UIStackView *cardsStack = [[UIStackView alloc] init];
        cardsStack.axis = UILayoutConstraintAxisVertical;
        cardsStack.spacing = 12.0;
        cardsStack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:cardsStack];

        UIImageView *rhCheck = nil;
        self.rootHideCard = [self buildModeCardWithTitle:DOLocalizedString(@"Mode_RootHide_Title")
                                                subtitle:DOLocalizedString(@"Mode_RootHide_Subtitle")
                                                iconName:@"eye.slash.fill"
                                                themeKey:themeKey
                                                     tag:DOJailbreakModeRootHide
                                           checkImageOut:&rhCheck];
        self.rootHideCheck = rhCheck;

        UIImageView *rlCheck = nil;
        self.rootlessCard = [self buildModeCardWithTitle:DOLocalizedString(@"Mode_Rootless_Title")
                                                subtitle:DOLocalizedString(@"Mode_Rootless_Subtitle")
                                                iconName:@"folder.fill"
                                                themeKey:themeKey
                                                     tag:DOJailbreakModeRootless
                                           checkImageOut:&rlCheck];
        self.rootlessCheck = rlCheck;

        [cardsStack addArrangedSubview:self.rootHideCard];
        [cardsStack addArrangedSubview:self.rootlessCard];

        UILabel *tooltip = [[UILabel alloc] init];
        tooltip.text = DOLocalizedString(@"Select_Jailbreak_Mode_Message");
        tooltip.textColor = [UIColor colorWithWhite:1.0 alpha:0.65];
        tooltip.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleFootnote weight:UIFontWeightRegular maximumPointSize:20];
        tooltip.adjustsFontForContentSizeCategory = YES;
        tooltip.textAlignment = NSTextAlignmentCenter;
        tooltip.numberOfLines = 0;
        tooltip.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:tooltip];

        __weak typeof(self) weakSelf = self;
        self.continueAction = [DOActionMenuButton buttonWithAction:[UIAction actionWithTitle:DOLocalizedString(@"Continue")
                                                                                       image:[UIImage systemImageNamed:@"arrow.right" withConfiguration:[DOGlobalAppearance smallIconImageConfiguration]]
                                                                                  identifier:@"continue-mode"
                                                                                     handler:^(__kindof UIAction * _Nonnull action) {
            [weakSelf handleContinue];
        }] chevron:NO];
        self.continueAction.layer.cornerRadius = 14.0;
        self.continueAction.layer.cornerCurve = kCACornerCurveContinuous;
        self.continueAction.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
        self.continueAction.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:self.continueAction];

        CGFloat continueHeight = MAX(50.0, [DODesignSystem scaledValueForTextStyle:UIFontTextStyleHeadline baseValue:50.0]);
        [NSLayoutConstraint activateConstraints:@[
            [cardsStack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-6.0],
            [cardsStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:24.0],
            [cardsStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-24.0],

            [title.bottomAnchor constraintEqualToAnchor:cardsStack.topAnchor constant:-22.0],
            [title.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20.0],
            [title.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20.0],

            [tooltip.topAnchor constraintEqualToAnchor:cardsStack.bottomAnchor constant:16.0],
            [tooltip.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:24.0],
            [tooltip.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-24.0],

            [self.continueAction.heightAnchor constraintGreaterThanOrEqualToConstant:continueHeight],
            [self.continueAction.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-28.0 - ([DOGlobalAppearance isHomeButtonDevice] ? 0 : 12.0)],
            [self.continueAction.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:24.0],
            [self.continueAction.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-24.0],
        ]];

        [self updateSelectionUI];
    }
    return self;
}

- (UIControl *)buildModeCardWithTitle:(NSString *)title
                             subtitle:(NSString *)subtitle
                             iconName:(NSString *)iconName
                             themeKey:(NSString *)themeKey
                                  tag:(NSInteger)tag
                        checkImageOut:(UIImageView **)checkImageOut
{
    UIControl *card = [[UIControl alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.tag = tag;
    card.layer.cornerRadius = 18.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 1.0;
    card.clipsToBounds = YES;
    [card addTarget:self action:@selector(modeCardTapped:) forControlEvents:UIControlEventTouchUpInside];

    DOLiquidGlassView *glass = [[DOLiquidGlassView alloc] initWithFrame:CGRectZero theme:themeKey style:DOLiquidGlassStyleButton];
    glass.userInteractionEnabled = NO;
    glass.translatesAutoresizingMaskIntoConstraints = NO;
    glass.layer.borderWidth = 0.0;
    glass.layer.shadowOpacity = 0.0;
    [card addSubview:glass];

    UIImageView *iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:iconName]];
    iconView.tintColor = [UIColor whiteColor];
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.userInteractionEnabled = NO;
    [card addSubview:iconView];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleHeadline weight:UIFontWeightSemibold maximumPointSize:24];
    titleLabel.userInteractionEnabled = NO;

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.text = subtitle;
    subtitleLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.68];
    subtitleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleCaption1 weight:UIFontWeightRegular maximumPointSize:17];
    subtitleLabel.numberOfLines = 0;
    subtitleLabel.userInteractionEnabled = NO;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, subtitleLabel]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    textStack.userInteractionEnabled = NO;
    [card addSubview:textStack];

    UIImageView *checkView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle"]];
    checkView.tintColor = [UIColor colorWithWhite:1.0 alpha:0.6];
    checkView.contentMode = UIViewContentModeScaleAspectFit;
    checkView.translatesAutoresizingMaskIntoConstraints = NO;
    checkView.userInteractionEnabled = NO;
    [card addSubview:checkView];
    if (checkImageOut) *checkImageOut = checkView;

    [NSLayoutConstraint activateConstraints:@[
        [card.heightAnchor constraintGreaterThanOrEqualToConstant:72.0],
        [glass.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [glass.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [glass.topAnchor constraintEqualToAnchor:card.topAnchor],
        [glass.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],

        [iconView.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [iconView.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [iconView.widthAnchor constraintEqualToConstant:28.0],
        [iconView.heightAnchor constraintEqualToConstant:28.0],

        [textStack.leadingAnchor constraintEqualToAnchor:iconView.trailingAnchor constant:14.0],
        [textStack.trailingAnchor constraintEqualToAnchor:checkView.leadingAnchor constant:-12.0],
        [textStack.topAnchor constraintEqualToAnchor:card.topAnchor constant:14.0],
        [textStack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14.0],

        [checkView.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],
        [checkView.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [checkView.widthAnchor constraintEqualToConstant:24.0],
        [checkView.heightAnchor constraintEqualToConstant:24.0],
    ]];

    return card;
}

- (void)modeCardTapped:(UIControl *)sender
{
    self.hasSelection = YES;
    self.selectedMode = (DOJailbreakMode)sender.tag;
    [self updateSelectionUI];
}

- (void)updateSelectionUI
{
    BOOL rhSelected = self.hasSelection && (self.selectedMode == DOJailbreakModeRootHide);
    BOOL rlSelected = self.hasSelection && (self.selectedMode == DOJailbreakModeRootless);

    self.rootHideCard.layer.borderColor = (rhSelected ? [UIColor colorWithWhite:1.0 alpha:0.9] : [UIColor colorWithWhite:1.0 alpha:0.20]).CGColor;
    self.rootHideCard.backgroundColor = [UIColor colorWithWhite:1.0 alpha:rhSelected ? 0.14 : 0.03];
    self.rootHideCheck.image = [UIImage systemImageNamed:rhSelected ? @"checkmark.circle.fill" : @"circle"];
    self.rootHideCheck.tintColor = rhSelected ? [UIColor whiteColor] : [UIColor colorWithWhite:1.0 alpha:0.5];

    self.rootlessCard.layer.borderColor = (rlSelected ? [UIColor colorWithWhite:1.0 alpha:0.9] : [UIColor colorWithWhite:1.0 alpha:0.20]).CGColor;
    self.rootlessCard.backgroundColor = [UIColor colorWithWhite:1.0 alpha:rlSelected ? 0.14 : 0.03];
    self.rootlessCheck.image = [UIImage systemImageNamed:rlSelected ? @"checkmark.circle.fill" : @"circle"];
    self.rootlessCheck.tintColor = rlSelected ? [UIColor whiteColor] : [UIColor colorWithWhite:1.0 alpha:0.5];

    self.continueAction.enabled = self.hasSelection;
    self.continueAction.backgroundColor = [UIColor colorWithWhite:1.0 alpha:self.hasSelection ? 0.22 : 0.08];
}

- (void)handleContinue
{
    if (!self.hasSelection || self.didContinue) {
        return;
    }
    self.didContinue = YES;
    if (self.completionCallback) {
        self.completionCallback(self.selectedMode);
    }
}

@end
