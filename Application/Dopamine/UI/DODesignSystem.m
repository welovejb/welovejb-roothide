//
//  DODesignSystem.m
//  Dopamine
//
//  Created by opencode on 12/27/2026.
//

#import "DODesignSystem.h"
#import "DOPreferenceManager.h"

NSString * const DOAnimationsPreferenceKey = @"animationsEnabled";
NSString * const DOSeasonalEffectsPreferenceKey = @"seasonalEffectsEnabled";
NSNotificationName const DOAnimationPreferencesDidChangeNotification = @"DOAnimationPreferencesDidChangeNotification";

static UIFont *DOBaseFontForTextStyle(UIFontTextStyle textStyle, UIFontWeight weight) {
    CGFloat size = 17.0;
    if ([textStyle isEqualToString:UIFontTextStyleLargeTitle]) size = 34.0;
    else if ([textStyle isEqualToString:UIFontTextStyleTitle1]) size = 28.0;
    else if ([textStyle isEqualToString:UIFontTextStyleTitle2]) size = 22.0;
    else if ([textStyle isEqualToString:UIFontTextStyleTitle3]) size = 20.0;
    else if ([textStyle isEqualToString:UIFontTextStyleHeadline]) size = 17.0;
    else if ([textStyle isEqualToString:UIFontTextStyleCallout]) size = 16.0;
    else if ([textStyle isEqualToString:UIFontTextStyleSubheadline]) size = 15.0;
    else if ([textStyle isEqualToString:UIFontTextStyleFootnote]) size = 13.0;
    else if ([textStyle isEqualToString:UIFontTextStyleCaption1]) size = 12.0;
    else if ([textStyle isEqualToString:UIFontTextStyleCaption2]) size = 11.0;
    return [UIFont systemFontOfSize:size weight:weight];
}

static void DONotifyAnimationPreferencesChanged(void) {
    if ([NSThread isMainThread]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:DOAnimationPreferencesDidChangeNotification object:nil];
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:DOAnimationPreferencesDidChangeNotification object:nil];
    });
}

@implementation DODesignSystem

+ (CGFloat)padding { return 20.0; }
+ (CGFloat)compactPadding { return 16.0; }
+ (CGFloat)cornerRadiusLarge { return 24.0; }
+ (CGFloat)cornerRadiusMedium { return 14.0; }

// Normal
+ (UIColor *)normalBackgroundColor { return [UIColor blackColor]; }
+ (UIColor *)normalAccentColor { return [UIColor whiteColor]; }
+ (UIColor *)normalGlassColor { return [UIColor colorWithWhite:0.06 alpha:0.30]; }

// Christmas
+ (UIColor *)christmasBackgroundColor { return [UIColor colorWithRed:0.0 green:0.28 blue:0.67 alpha:1.0]; } // Classic WeLoveJB Blue
+ (UIColor *)christmasAccentColor { return [UIColor whiteColor]; }
+ (UIColor *)christmasGlassColor { return [UIColor colorWithRed:0.04 green:0.10 blue:0.20 alpha:0.28]; }

// Tet
+ (UIColor *)tetBackgroundColor { return [UIColor colorWithRed:0.83 green:0.0 blue:0.0 alpha:1.0]; } // Traditional Red
+ (UIColor *)tetAccentColor { return [UIColor colorWithRed:1.0 green:0.84 blue:0.0 alpha:1.0]; } // Gold
+ (UIColor *)tetGlassColor { return [UIColor colorWithRed:0.22 green:0.04 blue:0.04 alpha:0.28]; }

#pragma mark - Theme resolution

+ (BOOL)isSeasonalThemeKey:(NSString *)themeKey {
    return [themeKey isEqualToString:@"default"]
        || [themeKey isEqualToString:@"christmas"]
        || [themeKey isEqualToString:@"tet"];
}

+ (UIColor *)backgroundColorForThemeKey:(NSString *)themeKey {
    if ([themeKey isEqualToString:@"christmas"]) {
        return [self christmasBackgroundColor];
    }
    if ([themeKey isEqualToString:@"tet"]) {
        return [self tetBackgroundColor];
    }
    return [self normalBackgroundColor];
}

+ (UIColor *)accentColorForThemeKey:(NSString *)themeKey {
    if ([themeKey isEqualToString:@"christmas"]) {
        return [self christmasAccentColor];
    }
    if ([themeKey isEqualToString:@"tet"]) {
        return [self tetAccentColor];
    }
    return [self normalAccentColor];
}

+ (UIColor *)glassTintColorForThemeKey:(NSString *)themeKey {
    if ([themeKey isEqualToString:@"christmas"]) {
        return [self christmasGlassColor];
    }
    if ([themeKey isEqualToString:@"tet"]) {
        return [self tetGlassColor];
    }
    return [self normalGlassColor];
}

+ (UIColor *)glassBorderColorForThemeKey:(NSString *)themeKey {
    if ([themeKey isEqualToString:@"christmas"]) {
        return [UIColor colorWithWhite:1.0 alpha:0.14];
    }
    if ([themeKey isEqualToString:@"tet"]) {
        return [[self tetAccentColor] colorWithAlphaComponent:0.18];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.12];
}

+ (UIColor *)glassGlowColorForThemeKey:(NSString *)themeKey {
    if ([themeKey isEqualToString:@"christmas"]) {
        return [UIColor colorWithWhite:1.0 alpha:0.05];
    }
    if ([themeKey isEqualToString:@"tet"]) {
        return [[self tetAccentColor] colorWithAlphaComponent:0.06];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.04];
}

+ (UIColor *)glassShadowColorForThemeKey:(NSString *)themeKey {
    return [UIColor colorWithWhite:0.0 alpha:0.2];
}

+ (UIBlurEffectStyle)blurEffectStyleForThemeKey:(NSString *)themeKey {
    // PHASE_2 design: Liquid Glass cards use SystemUltraThinMaterialDark.
    return UIBlurEffectStyleSystemUltraThinMaterialDark;
}

+ (CGFloat)cornerRadiusForStyle:(DOLiquidGlassStyle)style {
    switch (style) {
        case DOLiquidGlassStyleBackground:
            return 0.0;
        case DOLiquidGlassStyleCard:
            return [self cornerRadiusLarge];
        case DOLiquidGlassStyleButton:
        default:
            return [self cornerRadiusMedium];
    }
}

#pragma mark - Glass Helpers

+ (void)applyLiquidGlassEffectToView:(UIView *)view {
    [self applyLiquidGlassEffectToView:view themeKey:nil style:DOLiquidGlassStyleButton];
}

+ (void)applyLiquidGlassEffectToView:(UIView *)view themeKey:(NSString *)themeKey {
    [self applyLiquidGlassEffectToView:view themeKey:themeKey style:DOLiquidGlassStyleButton];
}

+ (void)applyLiquidGlassEffectToView:(UIView *)view themeKey:(NSString *)themeKey style:(DOLiquidGlassStyle)style {
    if (!view) {
        return;
    }

    CGFloat radius = [self cornerRadiusForStyle:style];
    view.layer.cornerRadius = radius;
    view.layer.cornerCurve = kCACornerCurveContinuous;

    if (style == DOLiquidGlassStyleBackground) {
        view.layer.masksToBounds = YES;
        view.layer.borderWidth = 0.0;
        view.layer.shadowOpacity = 0.0;
        view.layer.shadowPath = nil;
        return;
    }

    // Keep masksToBounds off so the drop shadow stays visible.
    view.layer.masksToBounds = NO;
    [self applyGlassBorderToLayer:view.layer themeKey:themeKey];

    view.layer.shadowColor = [self glassShadowColorForThemeKey:themeKey].CGColor;
    view.layer.shadowOffset = CGSizeMake(0.0, 8.0);
    view.layer.shadowRadius = 20.0;
    view.layer.shadowOpacity = 0.2;
    // Regenerate the shadow path after layout once the bounds are valid.
    view.layer.shadowPath = nil;
    if (!CGRectIsEmpty(view.bounds)) {
        view.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:view.bounds cornerRadius:radius].CGPath;
    }
}

+ (void)updateGlassShadowPathForView:(UIView *)view {
    if (!view) {
        return;
    }
    CALayer *layer = view.layer;
    if (layer.masksToBounds || layer.shadowOpacity <= 0.0) {
        return;
    }
    CGRect bounds = view.bounds;
    if (CGRectIsEmpty(bounds)) {
        return;
    }
    // Skip the bezier path when the bounds did not change.
    if (layer.shadowPath != NULL && CGRectEqualToRect(CGPathGetBoundingBox(layer.shadowPath), bounds)) {
        return;
    }
    layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:layer.cornerRadius].CGPath;
}

+ (void)applyGlassBorderToLayer:(CALayer *)layer {
    [self applyGlassBorderToLayer:layer themeKey:nil];
}

+ (void)applyGlassBorderToLayer:(CALayer *)layer themeKey:(NSString *)themeKey {
    if (!layer) {
        return;
    }
    layer.borderWidth = 0.5;
    layer.borderColor = [self glassBorderColorForThemeKey:themeKey].CGColor;
}

#pragma mark - Animation

+ (CGFloat)springDamping { return 0.8; }
+ (CGFloat)springVelocity { return 0.5; }
+ (CGFloat)pressScale { return 0.96; }
+ (NSTimeInterval)springDuration { return 0.5; }
+ (NSTimeInterval)quickDuration { return 0.2; }

+ (void)animateWithSpring:(void (^)(void))animations {
    [self animateWithSpring:animations completion:nil];
}

+ (void)animateWithSpring:(void (^)(void))animations completion:(void (^)(BOOL finished))completion {
    [self animateWithSpringDuration:[self springDuration] animations:animations completion:completion];
}

+ (void)animateWithSpringDuration:(NSTimeInterval)duration animations:(void (^)(void))animations completion:(void (^)(BOOL finished))completion {
    if (!animations) {
        if (completion) {
            completion(YES);
        }
        return;
    }
    if (![self isAnimationsEnabled]) {
        [UIView performWithoutAnimation:animations];
        if (completion) {
            completion(YES);
        }
        return;
    }
    if ([self isReduceMotionEnabled]) {
        [UIView performWithoutAnimation:animations];
        if (completion) {
            completion(YES);
        }
        return;
    }
    [UIView animateWithDuration:duration
                          delay:0.0
         usingSpringWithDamping:[self springDamping]
          initialSpringVelocity:[self springVelocity]
                        options:UIViewAnimationOptionCurveEaseInOut
                     animations:animations
                     completion:completion];
}

+ (void)setView:(UIView *)view pressed:(BOOL)pressed {
    if (!view) {
        return;
    }
    CGFloat scale = pressed ? [self pressScale] : 1.0;
    CGAffineTransform transform = CGAffineTransformMakeScale(scale, scale);
    if (![self isAnimationsEnabled]) {
        view.transform = transform;
        return;
    }
    if ([self isReduceMotionEnabled]) {
        // Non-motion alternative: change the size without animating.
        view.transform = transform;
        return;
    }
    [self animateWithSpringDuration:[self quickDuration] animations:^{
        view.transform = transform;
    } completion:nil];
}

+ (BOOL)isReduceMotionEnabled {
    return UIAccessibilityIsReduceMotionEnabled();
}

+ (BOOL)isAnimationsEnabled {
    return [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:DOAnimationsPreferenceKey fallback:YES];
}

+ (BOOL)isSeasonalEffectsEnabled {
    return [[DOPreferenceManager sharedManager] boolPreferenceValueForKey:DOSeasonalEffectsPreferenceKey fallback:YES];
}

+ (void)setAnimationsEnabled:(BOOL)enabled {
    [[DOPreferenceManager sharedManager] setPreferenceValue:@(enabled) forKey:DOAnimationsPreferenceKey];
    DONotifyAnimationPreferencesChanged();
}

+ (void)setSeasonalEffectsEnabled:(BOOL)enabled {
    [[DOPreferenceManager sharedManager] setPreferenceValue:@(enabled) forKey:DOSeasonalEffectsPreferenceKey];
    DONotifyAnimationPreferencesChanged();
}

#pragma mark - Dynamic Type

+ (UIFont *)scaledFontForTextStyle:(UIFontTextStyle)textStyle weight:(UIFontWeight)weight {
    return [self scaledFontForTextStyle:textStyle weight:weight maximumPointSize:0.0];
}

+ (UIFont *)scaledFontForTextStyle:(UIFontTextStyle)textStyle weight:(UIFontWeight)weight maximumPointSize:(CGFloat)maximumPointSize {
    UIFont *baseFont = DOBaseFontForTextStyle(textStyle, weight);
    UIFontMetrics *metrics = [UIFontMetrics metricsForTextStyle:textStyle ?: UIFontTextStyleBody];
    if (maximumPointSize > 0.0) {
        return [metrics scaledFontForFont:baseFont maximumPointSize:maximumPointSize];
    }
    return [metrics scaledFontForFont:baseFont];
}

+ (UIFont *)scaledMonospacedFontForTextStyle:(UIFontTextStyle)textStyle weight:(UIFontWeight)weight maximumPointSize:(CGFloat)maximumPointSize {
    UIFont *baseFont = [UIFont monospacedSystemFontOfSize:12.0 weight:weight];
    UIFontMetrics *metrics = [UIFontMetrics metricsForTextStyle:textStyle ?: UIFontTextStyleBody];
    if (maximumPointSize > 0.0) {
        return [metrics scaledFontForFont:baseFont maximumPointSize:maximumPointSize];
    }
    return [metrics scaledFontForFont:baseFont];
}

+ (CGFloat)scaledValueForTextStyle:(UIFontTextStyle)textStyle baseValue:(CGFloat)value {
    UIFontMetrics *metrics = [UIFontMetrics metricsForTextStyle:textStyle ?: UIFontTextStyleBody];
    return [metrics scaledValueForValue:value];
}

+ (CAFrameRateRange)preferredFrameRateRange {
    // Use 60 FPS as the preferred rate and allow ProMotion displays up to 120 FPS.
    // No code requires 120 FPS.
    return CAFrameRateRangeMake(60, 120, 60);
}

+ (void)animateCrossDissolveForView:(UIView *)view duration:(NSTimeInterval)duration changes:(void (^)(void))changes {
    if (!changes) {
        return;
    }
    if (!view || ![self isAnimationsEnabled]) {
        changes();
        return;
    }
    if (!view || [self isReduceMotionEnabled]) {
        changes();
        return;
    }
    [UIView transitionWithView:view
                      duration:duration
                       options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                    animations:changes
                    completion:nil];
}

+ (void)animateEntranceForView:(UIView *)view delay:(NSTimeInterval)delay {
    if (!view) {
        return;
    }
    if (![self isAnimationsEnabled]) {
        view.alpha = 1.0;
        view.transform = CGAffineTransformIdentity;
        return;
    }
    if ([self isReduceMotionEnabled]) {
        view.alpha = 1.0;
        view.transform = CGAffineTransformIdentity;
        return;
    }
    view.alpha = 0.0;
    view.transform = CGAffineTransformMakeTranslation(0.0, 12.0);
    __weak typeof(view) weakView = view;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(delay, 0.0) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self animateWithSpring:^{
            weakView.alpha = 1.0;
            weakView.transform = CGAffineTransformIdentity;
        }];
    });
}

@end
