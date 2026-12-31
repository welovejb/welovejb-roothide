//
//  DOActionMenuView.m
//  Dopamine
//
//  Created by tomt000 on 04/01/2024.
//

#import "DOActionMenuView.h"
#import "DOActionMenuButton.h"
#import "DOGlobalAppearance.h"
#import "DOThemeManager.h"
#import "DODesignSystem.h"
#import "DOLiquidGlassView.h"

@implementation DOActionMenuView

- (instancetype)initWithActions:(NSArray<UIAction*> *)actions delegate:(id<DOActionMenuDelegate>)delegate
{
    if (self = [super init])
    {
        [self setDelegate:delegate];
        [self setActions:actions];
        DOTheme *theme = [[DOThemeManager sharedInstance] enabledTheme];
        if ([DODesignSystem isSeasonalThemeKey:theme.key]) {
            self.backgroundColor = [UIColor clearColor];
            [DODesignSystem applyLiquidGlassEffectToView:self themeKey:theme.key style:DOLiquidGlassStyleCard];
            DOLiquidGlassView *glassView = [[DOLiquidGlassView alloc] initWithFrame:self.bounds theme:theme.key style:DOLiquidGlassStyleCard];
            glassView.userInteractionEnabled = NO;
            glassView.isAccessibilityElement = NO;
            glassView.accessibilityElementsHidden = YES;
            glassView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            glassView.layer.borderWidth = 0.0;
            glassView.layer.shadowOpacity = 0.0;
            [self insertSubview:glassView atIndex:0];
        } else {
            self.backgroundColor = [DOThemeManager menuColorWithAlpha:0.85];
            self.layer.cornerRadius = 14;
            self.layer.masksToBounds = YES;
            self.layer.cornerCurve = kCACornerCurveContinuous;
        }
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    [DODesignSystem updateGlassShadowPathForView:self];
}

- (void)setActions:(NSArray *)actions
{
    _actions = actions;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self refreshStack];
    });
}

-(void)refreshStack
{
    [self.buttonsView removeFromSuperview];
    self.buttonsView = [[UIStackView alloc] init];
    self.buttonsView.axis = UILayoutConstraintAxisVertical;
    self.buttonsView.translatesAutoresizingMaskIntoConstraints = NO;

    CGFloat baseButtonHeight = [DOGlobalAppearance isHomeButtonDevice] ? UI_ACTION_HEIGHT_HOME_BTN : UI_ACTION_HEIGHT;
    if ([DOGlobalAppearance isSmallDevice])
        baseButtonHeight = UI_ACTION_HEIGHT_TINY;
    CGFloat button_height = MAX(UI_MIN_TOUCH_TARGET, ceil([DODesignSystem scaledValueForTextStyle:UIFontTextStyleBody baseValue:baseButtonHeight]));

    [self.actions enumerateObjectsUsingBlock:^(UIAction *action, NSUInteger idx, BOOL *stop) {
        DOActionMenuButton *button = [DOActionMenuButton buttonWithAction:action chevron:[self.delegate actionMenuShowsChevronForAction:action]];
        button.enabled = [self.delegate actionMenuActionIsEnabled:action];
        [button setBottomSeparator:idx != self.actions.count - 1];
        [self.buttonsView addArrangedSubview:button];
        [NSLayoutConstraint activateConstraints:@[
            [button.heightAnchor constraintEqualToConstant:button_height],
            [button.widthAnchor constraintEqualToAnchor:self.buttonsView.widthAnchor]
        ]];
    }];

    [self addSubview:self.buttonsView];

    int inner_padding = [DOGlobalAppearance isSmallDevice] ? UI_INNER_PADDING_TINY : UI_INNER_PADDING;

    [NSLayoutConstraint activateConstraints:@[
        [self.buttonsView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:inner_padding],
        [self.buttonsView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-inner_padding],
        [self.buttonsView.topAnchor constraintEqualToAnchor:self.topAnchor constant:UI_INNER_TOP_PADDING],
        [self.buttonsView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-UI_INNER_TOP_PADDING],
    ]];

}

- (void)hide
{
    [self setUserInteractionEnabled:NO];
    CGAffineTransform transform = CGAffineTransformMakeTranslation(0, -75);
    transform = CGAffineTransformScale(transform, 0.6, 0.6);
    [DODesignSystem animateWithSpringDuration:0.3 animations:^{
        [self setAlpha:0.0];
        [self setTransform:transform];
    } completion:nil];
}

@end
