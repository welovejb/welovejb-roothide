//
//  DOHomeLogPanelView.m
//  WeLoveJB
//

#import "DOHomeLogPanelView.h"
#import "DOLiquidGlassView.h"
#import "DODesignSystem.h"
#import "DOUIManager.h"

@interface DOHomeLogPanelView ()

@property (nonatomic, strong) DOLiquidGlassView *glassView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) NSMutableArray<NSString *> *lines;

@end

@implementation DOHomeLogPanelView

- (instancetype)initWithThemeKey:(NSString *)themeKey
{
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.layer.cornerRadius = 22.0;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.clipsToBounds = YES;
        self.lines = [NSMutableArray new];

        self.glassView = [[DOLiquidGlassView alloc] initWithFrame:CGRectZero theme:(themeKey ?: @"default") style:DOLiquidGlassStyleCard];
        self.glassView.translatesAutoresizingMaskIntoConstraints = NO;
        self.glassView.userInteractionEnabled = NO;
        self.glassView.layer.shadowOpacity = 0.0;
        [self addSubview:self.glassView];

        UIView *headerRow = [[UIView alloc] init];
        headerRow.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:headerRow];

        self.statusDot = [[UIView alloc] init];
        self.statusDot.translatesAutoresizingMaskIntoConstraints = NO;
        self.statusDot.layer.cornerRadius = 4.0;
        self.statusDot.backgroundColor = [UIColor colorWithRed:0.35 green:0.95 blue:0.55 alpha:0.9];
        [headerRow addSubview:self.statusDot];

        self.titleLabel = [[UILabel alloc] init];
        self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.titleLabel.text = DOLocalizedString(@"Live_Logs_Title");
        self.titleLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.90];
        self.titleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleFootnote weight:UIFontWeightSemibold maximumPointSize:17];
        [headerRow addSubview:self.titleLabel];

        UIView *separator = [[UIView alloc] init];
        separator.translatesAutoresizingMaskIntoConstraints = NO;
        separator.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        [self addSubview:separator];

        self.textView = [[UITextView alloc] init];
        self.textView.translatesAutoresizingMaskIntoConstraints = NO;
        self.textView.backgroundColor = [UIColor clearColor];
        self.textView.textColor = [UIColor colorWithWhite:0.96 alpha:0.92];
        self.textView.editable = NO;
        self.textView.scrollEnabled = YES;
        self.textView.showsVerticalScrollIndicator = YES;
        self.textView.textContainerInset = UIEdgeInsetsMake(8.0, 12.0, 10.0, 12.0);
        self.textView.font = [DODesignSystem scaledMonospacedFontForTextStyle:UIFontTextStyleCaption1 weight:UIFontWeightRegular maximumPointSize:15];
        self.textView.adjustsFontForContentSizeCategory = YES;
        self.textView.text = [NSString stringWithFormat:@"> %@\n", DOLocalizedString(@"Live_Logs_Empty")];
        [self addSubview:self.textView];

        [NSLayoutConstraint activateConstraints:@[
            [self.glassView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [self.glassView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [self.glassView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [self.glassView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

            [headerRow.topAnchor constraintEqualToAnchor:self.topAnchor],
            [headerRow.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [headerRow.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [headerRow.heightAnchor constraintEqualToConstant:34.0],

            [self.statusDot.leadingAnchor constraintEqualToAnchor:headerRow.leadingAnchor constant:14.0],
            [self.statusDot.centerYAnchor constraintEqualToAnchor:headerRow.centerYAnchor],
            [self.statusDot.widthAnchor constraintEqualToConstant:8.0],
            [self.statusDot.heightAnchor constraintEqualToConstant:8.0],

            [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.statusDot.trailingAnchor constant:8.0],
            [self.titleLabel.centerYAnchor constraintEqualToAnchor:headerRow.centerYAnchor],
            [self.titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:headerRow.trailingAnchor constant:-14.0],

            [separator.topAnchor constraintEqualToAnchor:headerRow.bottomAnchor],
            [separator.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12.0],
            [separator.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12.0],
            [separator.heightAnchor constraintEqualToConstant:0.5],

            [self.textView.topAnchor constraintEqualToAnchor:separator.bottomAnchor],
            [self.textView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [self.textView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [self.textView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        ]];
    }
    return self;
}

- (void)clearLogs
{
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.lines removeAllObjects];
        self.textView.text = @"";
    });
}

- (BOOL)acceptsDebugLogs
{
    return [[DOUIManager sharedInstance] isDebug];
}

- (void)showLog:(NSString *)log
{
    if (!log) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showLog:log];
        });
        return;
    }

    [self.lines addObject:log];
    if (self.lines.count > 250) {
        [self.lines removeObjectsInRange:NSMakeRange(0, self.lines.count - 250)];
    }
    self.textView.text = [NSString stringWithFormat:@"> %@\n", [self.lines componentsJoinedByString:@"\n> "]];
    [UIView performWithoutAnimation:^{
        [self.textView scrollRangeToVisible:NSMakeRange(self.textView.text.length, 0)];
    }];
}

- (void)updateLog:(NSString *)log
{
    if (!log) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self updateLog:log];
        });
        return;
    }
    if (self.lines.count > 0) {
        self.lines[self.lines.count - 1] = log;
    } else {
        [self.lines addObject:log];
    }
    self.textView.text = [NSString stringWithFormat:@"> %@\n", [self.lines componentsJoinedByString:@"\n> "]];
    [UIView performWithoutAnimation:^{
        [self.textView scrollRangeToVisible:NSMakeRange(self.textView.text.length, 0)];
    }];
}

- (void)didComplete
{
    [self showLog:@"Done!"];
    dispatch_async(dispatch_get_main_queue(), ^{
        self.statusDot.backgroundColor = [UIColor colorWithRed:0.25 green:0.95 blue:0.45 alpha:1.0];
    });
}

@end
