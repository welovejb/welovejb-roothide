//
//  DOHeaderView.m
//  Dopamine
//
//  Created by tomt000 on 04/01/2024.
//

#import "DOHeaderView.h"
#import "DOThemeManager.h"
#import "DODesignSystem.h"
#import "DOLiquidGlassView.h"

@interface DOHeaderView ()

@property (nonatomic) UIImageView *logoView;

@end

@implementation DOHeaderView

-(id)initWithImage:(UIImage *)image subtitles:(NSArray<NSAttributedString *> *)subtitles {
    if (self = [super init]) {
        UIStackView *stackView = [[UIStackView alloc] init];
        stackView.axis = UILayoutConstraintAxisVertical;
        stackView.spacing = 2;
        stackView.translatesAutoresizingMaskIntoConstraints = NO;
        stackView.alignment = UIStackViewAlignmentLeading;

        [self addSubview:stackView];

        [NSLayoutConstraint activateConstraints:@[
            [stackView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:18],
            [stackView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-18],
            [stackView.topAnchor constraintEqualToAnchor:self.topAnchor constant:14],
            [stackView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14],
        ]];

        //1 - Add the logo to our stack
        self.logoView = [[UIImageView alloc] init];
        self.logoView.translatesAutoresizingMaskIntoConstraints = NO;
        self.logoView.image = [image imageWithAlignmentRectInsets:UIEdgeInsetsMake(7, 0, -7, 0)];
        self.logoView.contentMode = UIViewContentModeScaleAspectFit;
        self.logoView.isAccessibilityElement = YES;
        self.logoView.accessibilityLabel = @"WeLoveJB";
        self.logoView.accessibilityTraits = UIAccessibilityTraitImage | UIAccessibilityTraitHeader;
        [stackView addArrangedSubview:self.logoView];

        [NSLayoutConstraint activateConstraints:@[
            [self.logoView.heightAnchor constraintEqualToConstant:40],
            [self.logoView.widthAnchor constraintEqualToAnchor:self.logoView.heightAnchor multiplier:image.size.width / image.size.height],
        ]];

        //3 - Add our subtitles to our stack
        [subtitles enumerateObjectsUsingBlock:^(NSAttributedString *formatedText, NSUInteger idx, BOOL *stop) {
            UILabel *label = [[UILabel alloc] init];
            label.attributedText = formatedText;
            label.numberOfLines = 0;
            label.lineBreakMode = NSLineBreakByWordWrapping;
            label.adjustsFontForContentSizeCategory = YES;
            label.translatesAutoresizingMaskIntoConstraints = NO;
            [stackView addArrangedSubview:label];
        }];

        self.isAccessibilityElement = NO;
        self.accessibilityElementsHidden = NO;
        self.translatesAutoresizingMaskIntoConstraints = NO;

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
            [self insertSubview:glassView atIndex:0];
            [NSLayoutConstraint activateConstraints:@[
                [glassView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
                [glassView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
                [glassView.topAnchor constraintEqualToAnchor:self.topAnchor],
                [glassView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            ]];
        } else {
            self.backgroundColor = [UIColor clearColor];
            self.layer.borderWidth = 0.0;
            self.layer.shadowColor = [UIColor blackColor].CGColor;
            self.layer.shadowOffset = CGSizeMake(0.0, 2.0);
            self.layer.shadowRadius = theme.titleShadow ? 14.0 : 10.0;
            self.layer.shadowOpacity = theme.titleShadow ? 0.55 : 0.35;
        }
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [DODesignSystem updateGlassShadowPathForView:self];
}

@end
