//
//  DOJailbreakModePickerView.m
//  WeLoveJB
//
//  1:1 visual match with Dopamine's package manager picker:
//  centered title, two side-by-side 110x110 DOAppSwitch tiles with radio circles,
//  helper caption, and bottom full-width Continue pill button.
//

#import "DOJailbreakModePickerView.h"
#import "DOAppSwitch.h"
#import "DOUIManager.h"
#import "DOActionMenuButton.h"
#import "DOGlobalAppearance.h"
#import "DODesignSystem.h"

#define PADDING_BTN_CONTINUE 30

static UIImage *DOMakeModeIconImage(NSString *symbolName, UIColor *topColor, UIColor *bottomColor, UIColor *glyphColor)
{
    CGSize size = CGSizeMake(180.0, 180.0);
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1.0;
    format.opaque = YES;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef cg = ctx.CGContext;
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        NSArray *colors = @[(id)topColor.CGColor, (id)bottomColor.CGColor];
        CGFloat locs[2] = {0.0, 1.0};
        CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
        CGContextDrawLinearGradient(cg, grad, CGPointMake(0, 0), CGPointMake(size.width, size.height), 0);
        CGGradientRelease(grad);
        CGColorSpaceRelease(cs);

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:78.0 weight:UIImageSymbolWeightSemibold];
        UIImage *sym = [[UIImage systemImageNamed:symbolName withConfiguration:cfg] imageWithTintColor:glyphColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (sym) {
            CGSize s = sym.size;
            [sym drawInRect:CGRectMake((size.width - s.width) / 2.0, (size.height - s.height) / 2.0, s.width, s.height)];
        }
    }];
}

@interface DOJailbreakModePickerView ()

@property (nonatomic, strong) DOAppSwitch *rootHideSwitch;
@property (nonatomic, strong) DOAppSwitch *rootlessSwitch;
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

        UIStackView *switchStack = [[UIStackView alloc] init];
        switchStack.axis = UILayoutConstraintAxisHorizontal;
        switchStack.spacing = 24.0;
        switchStack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:switchStack];

        [NSLayoutConstraint activateConstraints:@[
            [switchStack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [switchStack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-([DOGlobalAppearance isHomeButtonDevice] ? 0 : 10)],
        ]];

        // RootHide icon (teal -> deep cyan, matching Sileo visual weight in reference screenshot)
        UIImage *rootHideIcon = DOMakeModeIconImage(
            @"eye.slash.fill",
            [UIColor colorWithRed:0.16 green:0.86 blue:0.78 alpha:1.0],
            [UIColor colorWithRed:0.06 green:0.56 blue:0.62 alpha:1.0],
            [UIColor whiteColor]
        );
        // Rootless icon (crisp white -> soft silver, matching Zebra visual weight in reference screenshot)
        UIImage *rootlessIcon = DOMakeModeIconImage(
            @"folder.fill",
            [UIColor colorWithRed:1.0 green:1.0 blue:1.0 alpha:1.0],
            [UIColor colorWithRed:0.89 green:0.92 blue:0.96 alpha:1.0],
            [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:1.0]
        );

        __weak typeof(self) weakSelf = self;

        self.rootHideSwitch = [[DOAppSwitch alloc] initWithIcon:rootHideIcon title:DOLocalizedString(@"Mode_RootHide_Title")];
        self.rootHideSwitch.translatesAutoresizingMaskIntoConstraints = NO;
        self.rootHideSwitch.selected = NO;
        self.rootHideSwitch.onSwitch = ^(BOOL enabled) {
            if (enabled) {
                [weakSelf.rootlessSwitch setSelected:NO];
                weakSelf.hasSelection = YES;
                weakSelf.selectedMode = DOJailbreakModeRootHide;
            } else if (weakSelf.selectedMode == DOJailbreakModeRootHide) {
                weakSelf.hasSelection = NO;
            }
            [weakSelf updateButtonState];
        };
        [switchStack addArrangedSubview:self.rootHideSwitch];

        self.rootlessSwitch = [[DOAppSwitch alloc] initWithIcon:rootlessIcon title:DOLocalizedString(@"Mode_Rootless_Title")];
        self.rootlessSwitch.translatesAutoresizingMaskIntoConstraints = NO;
        self.rootlessSwitch.selected = NO;
        self.rootlessSwitch.onSwitch = ^(BOOL enabled) {
            if (enabled) {
                [weakSelf.rootHideSwitch setSelected:NO];
                weakSelf.hasSelection = YES;
                weakSelf.selectedMode = DOJailbreakModeRootless;
            } else if (weakSelf.selectedMode == DOJailbreakModeRootless) {
                weakSelf.hasSelection = NO;
            }
            [weakSelf updateButtonState];
        };
        [switchStack addArrangedSubview:self.rootlessSwitch];

        [NSLayoutConstraint activateConstraints:@[
            [self.rootHideSwitch.widthAnchor constraintEqualToConstant:110],
            [self.rootHideSwitch.heightAnchor constraintEqualToConstant:110],
            [self.rootlessSwitch.widthAnchor constraintEqualToConstant:110],
            [self.rootlessSwitch.heightAnchor constraintEqualToConstant:110],
        ]];

        UILabel *title = [[UILabel alloc] init];
        title.text = DOLocalizedString(@"Status_Title_Select_Jailbreak_Mode");
        title.textColor = [UIColor whiteColor];
        title.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleTitle2 weight:UIFontWeightMedium maximumPointSize:34];
        title.adjustsFontForContentSizeCategory = YES;
        title.numberOfLines = 0;
        title.textAlignment = NSTextAlignmentCenter;
        title.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:title];

        [NSLayoutConstraint activateConstraints:@[
            [title.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [title.bottomAnchor constraintEqualToAnchor:switchStack.topAnchor constant:-30],
            [title.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:20],
            [title.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-20],
        ]];

        UILabel *tooltip = [[UILabel alloc] init];
        tooltip.text = DOLocalizedString(@"Select_Jailbreak_Mode_Message");
        tooltip.textColor = [UIColor colorWithWhite:1.0 alpha:0.5];
        tooltip.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleFootnote weight:UIFontWeightRegular maximumPointSize:24];
        tooltip.adjustsFontForContentSizeCategory = YES;
        tooltip.textAlignment = NSTextAlignmentCenter;
        tooltip.numberOfLines = 0;
        tooltip.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:tooltip];

        [NSLayoutConstraint activateConstraints:@[
            [tooltip.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [tooltip.topAnchor constraintEqualToAnchor:switchStack.bottomAnchor constant:15],
            [tooltip.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:24],
            [tooltip.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-24],
        ]];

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
            [self.continueAction.heightAnchor constraintGreaterThanOrEqualToConstant:continueHeight],
            [self.continueAction.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-PADDING_BTN_CONTINUE - ([DOGlobalAppearance isHomeButtonDevice] ? 0 : 10)],
            [self.continueAction.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:PADDING_BTN_CONTINUE],
            [self.continueAction.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-PADDING_BTN_CONTINUE],
        ]];

        [self updateButtonState];
    }
    return self;
}

- (void)updateButtonState
{
    self.continueAction.enabled = self.hasSelection;
    self.continueAction.backgroundColor = [UIColor colorWithWhite:1.0 alpha:self.hasSelection ? 0.2 : 0.1];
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
