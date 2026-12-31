//
//  DOLiquidGlassView.m
//  Dopamine
//
//  Created by opencode on 12/27/2026.
//

#import "DOLiquidGlassView.h"
#import "DODesignSystem.h"

@interface DOLiquidGlassView ()

@property (nonatomic, strong) UIView *metalGlassView;
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UIView *tintView;
@property (nonatomic, strong) UIView *glowView;
@property (nonatomic, strong) UIView *reflectionView;
@property (nonatomic, strong) CAGradientLayer *reflectionLayer;
@property (nonatomic, assign) UIBlurEffectStyle appliedBlurStyle;

@end

@implementation DOLiquidGlassView

- (instancetype)initWithFrame:(CGRect)frame withTheme:(NSString *)theme {
    return [self initWithFrame:frame theme:theme style:DOLiquidGlassStyleCard];
}

- (instancetype)initWithFrame:(CGRect)frame theme:(NSString *)theme style:(DOLiquidGlassStyle)style {
    self = [super initWithFrame:frame];
    if (self) {
        _theme = [theme copy] ?: @"default";
        _style = style;
        _refractionEnabled = YES;
        [self setupView];
    }
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder withTheme:(NSString *)theme {
    self = [super initWithCoder:coder];
    if (self) {
        _theme = [theme copy] ?: @"default";
        _style = DOLiquidGlassStyleCard;
        _refractionEnabled = YES;
        [self setupView];
    }
    return self;
}

- (void)setupView {
    self.backgroundColor = [UIColor clearColor];
    self.layer.masksToBounds = NO;
    self.isAccessibilityElement = NO;
    self.accessibilityElementsHidden = YES;

    [self setupMetalGlassView];
    [self setupBlurEffect];
    [self setupTintView];
    [self setupGlowView];
    [self setupReflection];
    [self updateThemeAppearance];
}

- (void)setupMetalGlassView {
    // Native WindowServer-composited UIVisualEffectView delivers silky 60/120 FPS
    // frosted glass without thick shader rim artifacts or CPU drawHierarchy stalls.
    // LiquidGlassKit remains available when explicitly opted in via preference.
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"WLJBEnableMetalGlass"]) {
        return;
    }
    if (_style == DOLiquidGlassStyleBackground || _metalGlassView) {
        return;
    }
    Class metalClass = NSClassFromString(@"DOLiquidGlassMetalView");
    if (!metalClass) {
        return;
    }
    SEL supportedSel = @selector(isSupported);
    if ([metalClass respondsToSelector:supportedSel]) {
        BOOL (*isSupportedFunc)(id, SEL) = (BOOL (*)(id, SEL))[metalClass methodForSelector:supportedSel];
        if (!isSupportedFunc(metalClass, supportedSel)) {
            return;
        }
    }
    UIView *view = [[metalClass alloc] initWithFrame:self.bounds];
    if (!view) {
        return;
    }
    SEL activeSel = @selector(isActive);
    if ([view respondsToSelector:activeSel]) {
        BOOL (*isActiveFunc)(id, SEL) = (BOOL (*)(id, SEL))[view methodForSelector:activeSel];
        if (!isActiveFunc(view, activeSel)) {
            return;
        }
    }
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    view.userInteractionEnabled = NO;
    _metalGlassView = view;
    [self insertSubview:_metalGlassView atIndex:0];
}

- (void)setupBlurEffect {
    UIBlurEffectStyle style = [DODesignSystem blurEffectStyleForThemeKey:self.theme];

    // Reuse the existing blur view and effect when the style did not change.
    if (_blurView && _appliedBlurStyle == style) {
        return;
    }

    UIBlurEffect *blurEffect = [UIBlurEffect effectWithStyle:[DODesignSystem blurEffectStyleForThemeKey:self.theme]];

    if (_blurView) {
        _blurView.effect = blurEffect;
        _appliedBlurStyle = style;
        return;
    }

    _appliedBlurStyle = style;
    _blurView = [[UIVisualEffectView alloc] initWithEffect:blurEffect];
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _blurView.userInteractionEnabled = NO;
    _blurView.clipsToBounds = YES;
    [self insertSubview:_blurView atIndex:0];
}

- (void)setupTintView {
    _tintView = [[UIView alloc] initWithFrame:self.bounds];
    _tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tintView.userInteractionEnabled = NO;
    _tintView.backgroundColor = [UIColor clearColor];
    [self insertSubview:_tintView aboveSubview:_blurView];
}

- (void)setupGlowView {
    _glowView = [[UIView alloc] initWithFrame:CGRectInset(self.bounds, 1.0, 1.0)];
    _glowView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _glowView.userInteractionEnabled = NO;
    _glowView.backgroundColor = [UIColor clearColor];
    [self insertSubview:_glowView aboveSubview:_tintView];
}

- (void)setupReflection {
    _reflectionView = [[UIView alloc] initWithFrame:self.bounds];
    _reflectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _reflectionView.userInteractionEnabled = NO;
    _reflectionView.backgroundColor = [UIColor clearColor];

    _reflectionLayer = [CAGradientLayer layer];
    _reflectionLayer.frame = _reflectionView.bounds;
    _reflectionLayer.startPoint = CGPointMake(0.0, 0.0);
    _reflectionLayer.endPoint = CGPointMake(0.7, 1.0);
    [_reflectionView.layer addSublayer:_reflectionLayer];

    [self insertSubview:_reflectionView aboveSubview:_glowView];
}

- (CGFloat)resolvedCornerRadius {
    if (_style == DOLiquidGlassStyleBackground) {
        return 0.0;
    }
    return [DODesignSystem cornerRadiusForStyle:_style];
}

- (void)updateThemeAppearance {
    CGFloat radius = [self resolvedCornerRadius];
    NSString *themeKey = self.theme;

    [DODesignSystem applyLiquidGlassEffectToView:self themeKey:themeKey style:_style];

    [self setupBlurEffect];

    BOOL usingMetalGlass = NO;
    if (_style != DOLiquidGlassStyleBackground && _metalGlassView) {
        usingMetalGlass = YES;
        _metalGlassView.hidden = NO;
        SEL configSel = @selector(configureWithCornerRadius:tintColor:refractionEnabled:);
        if ([_metalGlassView respondsToSelector:configSel]) {
            UIColor *tint = [DODesignSystem glassTintColorForThemeKey:themeKey];
            void (*configFunc)(id, SEL, CGFloat, UIColor *, BOOL) = (void (*)(id, SEL, CGFloat, UIColor *, BOOL))[_metalGlassView methodForSelector:configSel];
            configFunc(_metalGlassView, configSel, radius, tint, _refractionEnabled);
        }
    } else if (_metalGlassView) {
        _metalGlassView.hidden = YES;
    }

    _tintView.hidden = (_style == DOLiquidGlassStyleBackground || usingMetalGlass);
    _tintView.backgroundColor = [DODesignSystem glassTintColorForThemeKey:themeKey];
    _tintView.layer.cornerRadius = radius;
    _tintView.layer.cornerCurve = kCACornerCurveContinuous;
    _tintView.layer.masksToBounds = YES;

    // Disable inner 1pt border so cards have a clean, borderless Dopamine-style frosted look.
    _glowView.hidden = YES;
    _glowView.layer.cornerRadius = MAX(radius - 1.0, 0.0);
    _glowView.layer.cornerCurve = kCACornerCurveContinuous;
    _glowView.layer.borderWidth = 0.0;
    _glowView.layer.borderColor = [DODesignSystem glassGlowColorForThemeKey:themeKey].CGColor;

    // Native frosted blur (subtle translucent dim so text stays crisp over bright wallpapers).
    _blurView.hidden = usingMetalGlass;
    _blurView.alpha = (_style == DOLiquidGlassStyleBackground) ? 0.55 : 0.88;
    _blurView.layer.cornerRadius = radius;
    _blurView.layer.cornerCurve = kCACornerCurveContinuous;
    _blurView.layer.masksToBounds = YES;

    BOOL showReflection = (_refractionEnabled && _style != DOLiquidGlassStyleBackground && !usingMetalGlass);
    _reflectionView.hidden = !showReflection;
    _reflectionView.layer.cornerRadius = radius;
    _reflectionView.layer.cornerCurve = kCACornerCurveContinuous;
    _reflectionView.layer.masksToBounds = YES;
    UIColor *reflectionColor = [DODesignSystem accentColorForThemeKey:themeKey];
    _reflectionLayer.locations = @[@0.0, @0.45, @1.0];
    _reflectionLayer.colors = @[
        (id)[reflectionColor colorWithAlphaComponent:0.06].CGColor,
        (id)[reflectionColor colorWithAlphaComponent:0.00].CGColor,
        (id)[reflectionColor colorWithAlphaComponent:0.03].CGColor,
    ];

    [self setNeedsLayout];
}

- (void)setTheme:(NSString *)theme {
    [self setTheme:theme animated:YES];
}

- (void)setTheme:(NSString *)theme animated:(BOOL)animated {
    NSString *resolvedTheme = theme ?: @"default";
    if ([_theme isEqualToString:resolvedTheme]) {
        return;
    }

    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf setTheme:resolvedTheme];
        });
        return;
    }

    _theme = [resolvedTheme copy];
    if (animated && self.window) {
        __weak typeof(self) weakSelf = self;
        [DODesignSystem animateCrossDissolveForView:self duration:0.35 changes:^{
            [weakSelf updateThemeAppearance];
        }];
    } else {
        [self updateThemeAppearance];
    }
}

- (void)setStyle:(DOLiquidGlassStyle)style {
    if (_style == style) {
        return;
    }

    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf setStyle:style];
        });
        return;
    }

    _style = style;
    [self updateThemeAppearance];
}

- (void)setRefractionEnabled:(BOOL)refractionEnabled {
    if (_refractionEnabled == refractionEnabled) {
        return;
    }
    _refractionEnabled = refractionEnabled;
    if ([NSThread isMainThread]) {
        [self updateThemeAppearance];
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat radius = [self resolvedCornerRadius];

    _metalGlassView.frame = self.bounds;
    _metalGlassView.layer.cornerRadius = radius;
    _blurView.frame = self.bounds;
    _blurView.layer.cornerRadius = radius;
    _tintView.frame = self.bounds;
    _tintView.layer.cornerRadius = radius;
    _glowView.frame = CGRectInset(self.bounds, 1.0, 1.0);
    _glowView.layer.cornerRadius = MAX(radius - 1.0, 0.0);
    _reflectionView.frame = self.bounds;
    _reflectionView.layer.cornerRadius = radius;
    _reflectionLayer.frame = _reflectionView.bounds;

    if (_style != DOLiquidGlassStyleBackground) {
        self.layer.cornerRadius = radius;
        [DODesignSystem updateGlassShadowPathForView:self];
    }
}

@end
