//
//  DOIPAInstallerViewController.m
//  WeLoveJB
//

#import "DOIPAInstallerViewController.h"
#import "DOIPAInstallerService.h"
#import "DOEnvironmentManager.h"
#import "DOUIManager.h"
#import "DODesignSystem.h"
#import "DOLiquidGlassView.h"
#import "DOThemeManager.h"
#import "DOGlobalAppearance.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface DOIPAInstallerViewController () <UIDocumentPickerDelegate, UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UITextView *logTextView;
@property (nonatomic, strong) UIButton *pickButton;
@property (nonatomic, strong) NSArray<NSDictionary *> *apps;

@end

@implementation DOIPAInstallerViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    [self setupUI];
    [self reloadInstalledApps];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self reloadInstalledApps];
}

- (void)setupUI
{
    NSString *themeKey = [[DOThemeManager sharedInstance] enabledTheme].key ?: @"default";

    DOLiquidGlassView *card = [[DOLiquidGlassView alloc] initWithFrame:CGRectZero theme:themeKey style:DOLiquidGlassStyleCard];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:card];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = DOLocalizedString(@"IPA_Installer_Title");
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleTitle2 weight:UIFontWeightBold maximumPointSize:28];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:titleLabel];

    UILabel *subtitleLabel = [[UILabel alloc] init];
    subtitleLabel.text = [DOEnvironmentManager sharedManager].isJailbroken ? DOLocalizedString(@"IPA_Installer_Subtitle") : DOLocalizedString(@"IPA_Installer_Not_Jailbroken");
    subtitleLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    subtitleLabel.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleFootnote weight:UIFontWeightRegular maximumPointSize:17];
    subtitleLabel.numberOfLines = 0;
    subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:subtitleLabel];

    self.pickButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.pickButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIButtonConfiguration *cfg = [UIButtonConfiguration filledButtonConfiguration];
    cfg.title = DOLocalizedString(@"IPA_Installer_Pick_Button");
    cfg.image = [UIImage systemImageNamed:@"plus.app.fill"];
    cfg.imagePadding = 8.0;
    cfg.cornerStyle = UIButtonConfigurationCornerStyleLarge;
    cfg.baseBackgroundColor = [UIColor colorWithWhite:1.0 alpha:0.18];
    cfg.baseForegroundColor = [UIColor whiteColor];
    self.pickButton.configuration = cfg;
    [self.pickButton addTarget:self action:@selector(pickFileTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:self.pickButton];

    self.logTextView = [[UITextView alloc] init];
    self.logTextView.translatesAutoresizingMaskIntoConstraints = NO;
    self.logTextView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
    self.logTextView.textColor = [UIColor colorWithWhite:0.95 alpha:1.0];
    self.logTextView.font = [DODesignSystem scaledMonospacedFontForTextStyle:UIFontTextStyleCaption1 weight:UIFontWeightRegular maximumPointSize:15];
    self.logTextView.editable = NO;
    self.logTextView.layer.cornerRadius = 12.0;
    self.logTextView.clipsToBounds = YES;
    self.logTextView.text = @"> Ready (no CoreTrust — uses ldid + uicache)\n";
    [card addSubview:self.logTextView];

    UILabel *listHeader = [[UILabel alloc] init];
    listHeader.text = DOLocalizedString(@"IPA_Installer_Installed_Header");
    listHeader.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
    listHeader.font = [DODesignSystem scaledFontForTextStyle:UIFontTextStyleHeadline weight:UIFontWeightSemibold maximumPointSize:20];
    listHeader.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:listHeader];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.layer.cornerRadius = 12.0;
    self.tableView.clipsToBounds = YES;
    [card addSubview:self.tableView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:safe.topAnchor constant:62.0],
        [card.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-16.0],
        [card.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20.0],
        [card.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20.0],

        [titleLabel.topAnchor constraintEqualToAnchor:card.topAnchor constant:18.0],
        [titleLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [titleLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],

        [subtitleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:6.0],
        [subtitleLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [subtitleLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],

        [self.pickButton.topAnchor constraintEqualToAnchor:subtitleLabel.bottomAnchor constant:14.0],
        [self.pickButton.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [self.pickButton.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],
        [self.pickButton.heightAnchor constraintEqualToConstant:48.0],

        [self.logTextView.topAnchor constraintEqualToAnchor:self.pickButton.bottomAnchor constant:12.0],
        [self.logTextView.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [self.logTextView.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],
        [self.logTextView.heightAnchor constraintEqualToConstant:110.0],

        [listHeader.topAnchor constraintEqualToAnchor:self.logTextView.bottomAnchor constant:14.0],
        [listHeader.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [listHeader.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],

        [self.tableView.topAnchor constraintEqualToAnchor:listHeader.bottomAnchor constant:8.0],
        [self.tableView.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12.0],
        [self.tableView.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12.0],
        [self.tableView.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14.0],
    ]];
}

- (void)appendLog:(NSString *)line
{
    self.logTextView.text = [self.logTextView.text stringByAppendingFormat:@"> %@\n", line];
    [self.logTextView scrollRangeToVisible:NSMakeRange(self.logTextView.text.length, 0)];
}

- (void)reloadInstalledApps
{
    self.apps = [DOIPAInstallerService installedJailbreakApps];
    [self.tableView reloadData];
}

- (void)pickFileTapped
{
    if (![DOEnvironmentManager sharedManager].isJailbroken) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"WeLoveJB"
                                                                       message:DOLocalizedString(@"IPA_Installer_Not_Jailbroken")
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Close") style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    NSMutableArray<UTType *> *types = [NSMutableArray arrayWithObject:UTTypeData];
    UTType *ipaType = [UTType typeWithFilenameExtension:@"ipa"];
    if (ipaType) [types addObject:ipaType];
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    NSURL *url = urls.firstObject;
    if (!url) return;

    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:url.lastPathComponent ?: @"package.ipa"];
    [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
    NSError *copyErr = nil;
    if (![[NSFileManager defaultManager] copyItemAtPath:url.path toPath:tmpPath error:&copyErr]) {
        if (scoped) [url stopAccessingSecurityScopedResource];
        [self appendLog:(copyErr.localizedDescription ?: @"Could not copy selected file.")];
        return;
    }
    if (scoped) [url stopAccessingSecurityScopedResource];

    self.pickButton.enabled = NO;
    [self appendLog:[NSString stringWithFormat:@"Installing %@...", url.lastPathComponent]];

    __weak typeof(self) weakSelf = self;
    [DOIPAInstallerService installPackageAtPath:tmpPath log:^(NSString *line) {
        [weakSelf appendLog:line];
    } completion:^(NSError * _Nullable error, NSString * _Nullable installedAppName) {
        [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
        weakSelf.pickButton.enabled = YES;
        if (error) {
            [weakSelf appendLog:[NSString stringWithFormat:@"ERROR: %@", error.localizedDescription]];
        } else {
            [weakSelf appendLog:[NSString stringWithFormat:@"SUCCESS: Installed %@", installedAppName ?: @"app"]];
            [weakSelf reloadInstalledApps];
        }
    }];
}

#pragma mark - TableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return MAX(1, (NSInteger)self.apps.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ipa_app"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ipa_app"];
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    }
    if (self.apps.count == 0) {
        cell.textLabel.text = [DOEnvironmentManager sharedManager].isJailbroken ? @"No apps installed yet." : DOLocalizedString(@"IPA_Installer_Not_Jailbroken");
        cell.detailTextLabel.text = nil;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *app = self.apps[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@ (%@)", app[@"name"], app[@"version"]];
    cell.detailTextLabel.text = app[@"bundleId"];
    cell.selectionStyle = [app[@"removable"] boolValue] ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.apps.count == 0) return;
    NSDictionary *app = self.apps[indexPath.row];
    if (![app[@"removable"] boolValue]) return;

    NSString *appPath = app[@"path"];
    NSString *appName = app[@"name"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Uninstall %@?", appName]
                                                                   message:app[@"bundleId"]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:DOLocalizedString(@"Button_Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Uninstall" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        NSError *err = [DOIPAInstallerService uninstallAppAtPath:appPath];
        if (err) {
            [self appendLog:[NSString stringWithFormat:@"Uninstall failed: %@", err.localizedDescription]];
        } else {
            [self appendLog:[NSString stringWithFormat:@"Removed %@", appName]];
            [self reloadInstalledApps];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
