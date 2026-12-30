//
//  DOGlassInfoCell.m
//  Dopamine
//
//  Created for Phase 11: Settings redesign.
//

#import "DOGlassInfoCell.h"
#import "DODesignSystem.h"
#import "DOThemeManager.h"

@interface DOGlassInfoCell ()

@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *valueLabel;

@end

@implementation DOGlassInfoCell

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier specifier:(PSSpecifier *)specifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier];
    if (self) {
        [self setupContent];
        [self applySpecifier:specifier];
    }
    return self;
}

- (id)initWithSpecifier:(PSSpecifier *)specifier
{
    return [self initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil specifier:specifier];
}

- (void)setupContent
{
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    self.backgroundColor = [UIColor clearColor];
    self.contentView.backgroundColor = [UIColor clearColor];
    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitStaticText;

    self.cardView = [[UIView alloc] init];
    self.cardView.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardView.userInteractionEnabled = NO;
    self.cardView.layer.cornerRadius = [DODesignSystem cornerRadiusMedium];
    self.cardView.layer.cornerCurve = kCACornerCurveContinuous;
    self.cardView.layer.borderWidth = 0.5;
    [self.contentView addSubview:self.cardView];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleFootnote weight:UIFontWeightMedium maximumPointSize:22];
    self.titleLabel.adjustsFontForContentSizeCategory = YES;
    self.titleLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
    self.titleLabel.numberOfLines = 0;
    self.titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [self.cardView addSubview:self.titleLabel];

    self.valueLabel = [[UILabel alloc] init];
    self.valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.valueLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleCallout weight:UIFontWeightSemibold maximumPointSize:28];
    self.valueLabel.adjustsFontForContentSizeCategory = YES;
    self.valueLabel.textColor = [UIColor whiteColor];
    self.valueLabel.numberOfLines = 0;
    self.valueLabel.lineBreakMode = NSLineBreakByWordWrapping;
    [self.cardView addSubview:self.valueLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.cardView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
        [self.cardView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
        [self.cardView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],
        [self.cardView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],

        [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.cardView.leadingAnchor constant:14],
        [self.titleLabel.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-14],
        [self.titleLabel.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:10],

        [self.valueLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
        [self.valueLabel.trailingAnchor constraintEqualToAnchor:self.titleLabel.trailingAnchor],
        [self.valueLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:4],
        [self.valueLabel.bottomAnchor constraintEqualToAnchor:self.cardView.bottomAnchor constant:-10],
    ]];
}

- (void)applySpecifier:(PSSpecifier *)specifier
{
    if (!specifier || !self.cardView) {
        return;
    }
    self.textLabel.text = nil;
    self.textLabel.hidden = YES;
    self.detailTextLabel.text = nil;
    self.detailTextLabel.hidden = YES;
    self.titleLabel.text = [specifier propertyForKey:@"infoTitle"];
    self.valueLabel.text = [specifier propertyForKey:@"infoValue"];
    NSString *title = self.titleLabel.text ?: @"";
    NSString *value = [self.valueLabel.text stringByReplacingOccurrencesOfString:@"\n" withString:@", "] ?: @"";
    self.accessibilityLabel = value.length > 0 ? [NSString stringWithFormat:@"%@, %@", title, value] : title;
    [self applyTheme];
}

- (void)applyTheme
{
    DOTheme *theme = [[DOThemeManager sharedInstance] enabledTheme];
    self.cardView.backgroundColor = [DODesignSystem glassTintColorForThemeKey:theme.key];
    self.cardView.layer.borderColor = [DODesignSystem glassBorderColorForThemeKey:theme.key].CGColor;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier
{
    [self applySpecifier:specifier];
}

- (CGFloat)preferredHeightForWidth:(CGFloat)width
{
    NSString *value = self.valueLabel.text ?: @"";
    NSInteger lineCount = MAX(1, (NSInteger)[value componentsSeparatedByString:@"\n"].count);
    CGFloat baseHeight = [value containsString:@"\n"] ? 86.0 : 68.0;
    CGFloat contentHeight = ceil(self.titleLabel.font.lineHeight) + (ceil(self.valueLabel.font.lineHeight) * lineCount) + 32.0;
    return MAX(baseHeight, contentHeight);
}

@end
