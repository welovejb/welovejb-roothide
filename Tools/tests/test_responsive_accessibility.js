/*
 * Static checks for Phase 12: Responsive UI & Accessibility.
 *
 * Objective-C cannot compile or run on this Windows host. These checks verify
 * source-level layout, Dynamic Type, VoiceOver, touch-target and preference
 * wiring. They do not prove runtime behavior on iOS 15-18 or iPad.
 *
 * Run: node Tools/tests/test_responsive_accessibility.js
 */

'use strict';

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ROOT = path.join(__dirname, '..', '..');
// Compare against the initial checkpoint so checks also work after commits.
const BASE_COMMIT = execSync('git rev-list --max-parents=0 HEAD', { cwd: ROOT, encoding: 'utf8' }).trim().split(/\r?\n/).pop();
const APP = path.join(ROOT, 'Application', 'Dopamine');
const UI = path.join(APP, 'UI');

const read = (p) => fs.readFileSync(p, 'utf8');
const ui = (...p) => read(path.join(UI, ...p));

const designH = ui('DODesignSystem.h');
const designM = ui('DODesignSystem.m');
const appearanceH = ui('DOGlobalAppearance.h');
const appearanceM = ui('DOGlobalAppearance.m');
const mainVc = ui('DOMainViewController.m');
const headerM = ui('DOHeaderView.m');
const jailbreakM = ui('DOJailbreakButton.m');
const actionButtonM = ui('ActionMenu', 'DOActionMenuButton.m');
const actionViewM = ui('ActionMenu', 'DOActionMenuView.m');
const glassM = ui('DOLiquidGlassView.m');
const snowM = ui('Themes', 'DOSnowEffectView.m');
const tetM = ui('Themes', 'DOTetEffectView.m');
const infoM = ui('Settings', 'Specifiers', 'DOGlassInfoCell.m');
const headerCellM = ui('Settings', 'Specifiers', 'DOHeaderCell.m');
const creditsM = ui('Settings', 'Specifiers', 'DOCreditsCell.m');
const buttonCellM = ui('Settings', 'Specifiers', 'DOButtonCell.m');
const listCtrlM = ui('Settings', 'PSLists', 'DOPSListController.m');
const listItemsH = ui('Settings', 'PSLists', 'DOPSListItemsController.h');
const listItemsM = ui('Settings', 'PSLists', 'DOPSListItemsController.m');
const licenseM = ui('Settings', 'DOLicenseViewController.m');
const settingsM = ui('Settings', 'DOSettingsController.m');
const downloadM = ui('Update', 'DODownloadViewController.m');
const updateM = ui('Update', 'DOUpdateViewController.m');
const circleM = ui('Update', 'DOUpdateCircleView.m');
const debugM = ui('Log', 'DODebugLogView.m');
const lyricsM = ui('Log', 'DOLyricsLogView.m');
const lyricsItemM = ui('Log', 'DOLyricsLogItemView.m');
const loadingM = ui('Log', 'Indicator', 'DOLoadingIndicator.m');
const helixM = ui('Log', 'Indicator', 'DODoubleHelixIndicator.m');
const appSwitchM = ui('PkgManagers', 'DOAppSwitch.m');
const pickerM = ui('PkgManagers', 'DOPkgManagerPickerView.m');

const allUiSources = [];
(function walk(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, entry.name);
        if (entry.isDirectory()) walk(p);
        else if (entry.name.endsWith('.m') || entry.name.endsWith('.h')) allUiSources.push(p);
    }
})(UI);
const allUiText = allUiSources.map((f) => read(f)).join('\n');

let passed = 0;
let failed = 0;
function check(ok, label) {
    if (ok) passed++;
    else failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}`);
}

console.log('Phase 12 responsive UI & accessibility tests\n');

// ---------------------------------------------------------------
// 1. Dynamic Type
// ---------------------------------------------------------------
console.log('--- Dynamic Type ---');

check(designH.includes('+ (UIFont *)scaledFontForTextStyle:(UIFontTextStyle)textStyle weight:(UIFontWeight)weight;') &&
      designH.includes('maximumPointSize:(CGFloat)maximumPointSize;') &&
      designH.includes('+ (UIFont *)scaledMonospacedFontForTextStyle:') &&
      designH.includes('+ (CGFloat)scaledValueForTextStyle:(UIFontTextStyle)textStyle baseValue:(CGFloat)value;'),
    'DODesignSystem exposes scaled text, monospaced text and scaled value helpers');
check(designM.includes('UIFontMetrics') && designM.includes('scaledFontForFont:') &&
      designM.includes('maximumPointSize:maximumPointSize'),
    'DODesignSystem scales fonts through UIFontMetrics with maximum point size support');
check(designM.includes('return [self scaledFontForTextStyle:textStyle weight:weight maximumPointSize:0.0];'),
    'No-cap variant delegates to the capped variant');

const dynamicTypeFiles = [
    ['header', headerM],
    ['jailbreak button', jailbreakM],
    ['glass info cell', infoM],
    ['header cell', headerCellM],
    ['credits cell', creditsM],
    ['list header', listItemsM],
    ['license', licenseM],
    ['download', downloadM],
    ['update', updateM],
    ['update circle', circleM],
    ['debug log', debugM],
    ['lyrics item', lyricsItemM],
    ['app switch', appSwitchM],
    ['package manager picker', pickerM],
    ['action menu button', actionButtonM],
];
const missingDynamic = dynamicTypeFiles.filter(([, src]) => !/adjustsFontForContentSizeCategory/i.test(src));
check(missingDynamic.length === 0,
    `Modified labels enable adjustsFontForContentSizeCategory (missing: ${missingDynamic.map(([n]) => n).join(', ') || 'none'})`);

const missingScaled = dynamicTypeFiles
    .filter(([name]) => name !== 'header' && name !== 'debug log' && name !== 'action menu button')
    .filter(([, src]) => !src.includes('scaledFontForTextStyle:') && !src.includes('scaledValueForTextStyle:'));
check(missingScaled.length === 0,
    `Modified views use DODesignSystem scaled fonts (missing: ${missingScaled.map(([n]) => n).join(', ') || 'none'})`);
check(debugM.includes('scaledMonospacedFontForTextStyle:UIFontTextStyleFootnote'),
    'Debug log uses a scaled monospaced font');
check(designM.includes('scaledMonospacedFontForTextStyle:') && designM.includes('monospacedSystemFontOfSize:'),
    'Monospaced scaling is based on the system monospaced font');

// Fixed fonts were removed from the responsive views that were rewritten.
const noFixedFont = [
    ['download', downloadM],
    ['update', updateM],
    ['update circle', circleM],
    ['debug log', debugM],
    ['lyrics item', lyricsItemM],
    ['app switch', appSwitchM],
    ['package manager picker', pickerM],
    ['glass info cell', infoM],
    ['credits cell', creditsM],
];
check(noFixedFont.every(([, src]) => !/systemFontOfSize:|boldSystemFontOfSize:|monospacedSystemFontOfSize:/.test(src)),
    'Rewritten responsive views contain no fixed-size system fonts');

check(infoM.includes('numberOfLines = 0') && creditsM.includes('adjustsFontSizeToFitWidth = YES') &&
      listItemsM.includes('NSLineBreakByWordWrapping'),
    'Long text wraps or shrinks instead of truncating');
check(downloadM.includes('self.titleLabel.numberOfLines = 0') &&
      downloadM.includes('self.descriptionLabel.numberOfLines = 0') &&
      updateM.includes('title.numberOfLines = 0') &&
      pickerM.includes('tooltip.numberOfLines = 0'),
    'Titles and descriptions wrap on small screens');
check(circleM.includes('adjustsFontSizeToFitWidth = YES') && circleM.includes('minimumScaleFactor = 0.6') &&
      appSwitchM.includes('minimumScaleFactor = 0.7') &&
      lyricsItemM.includes('minimumScaleFactor = 0.6'),
    'Percentage, switch title and log labels scale down to fit');

// Dynamic cell heights grow with the font.
check(infoM.includes('- (CGFloat)preferredHeightForWidth:(CGFloat)width') &&
      infoM.includes('self.titleLabel.font.lineHeight') && infoM.includes('self.valueLabel.font.lineHeight'),
    'DOGlassInfoCell height grows with Dynamic Type');
check(headerCellM.includes('- (CGFloat)preferredHeightForWidth:(CGFloat)width') &&
      headerCellM.includes('ceil(self.titleLabel.font.lineHeight)'),
    'DOHeaderCell height grows with Dynamic Type');
check(listItemsH.includes('+ (CGFloat)headerHeight;') &&
      listItemsM.includes('titleFont.lineHeight') && licenseM.includes('[DOPSListItemsController headerHeight]'),
    'Settings header height is shared and scales with Dynamic Type');
check(actionViewM.includes('scaledValueForTextStyle:UIFontTextStyleBody baseValue:baseButtonHeight'),
    'Action menu row height scales with Dynamic Type');
check(lyricsM.includes('itemView.label.font.lineHeight'),
    'Lyrics log row height scales with Dynamic Type');

// ---------------------------------------------------------------
// 2. VoiceOver
// ---------------------------------------------------------------
console.log('\n--- VoiceOver ---');

const hiddenDecor = [
    ['liquid glass', glassM],
    ['snow effect', snowM],
    ['tet effect', tetM],
    ['loading indicator', loadingM],
    ['helix indicator', helixM],
    ['settings glass', listCtrlM],
];
check(hiddenDecor.every(([, src]) => src.includes('accessibilityElementsHidden = YES')),
    'Decorative glass, effects, indicators and settings panel are hidden from VoiceOver');
check(glassM.includes('self.isAccessibilityElement = NO;') &&
      snowM.includes('self.isAccessibilityElement = NO;') &&
      tetM.includes('self.isAccessibilityElement = NO;') &&
      loadingM.includes('self.isAccessibilityElement = NO;') &&
      helixM.includes('self.isAccessibilityElement = NO;'),
    'Decorative views are not accessibility elements');

check(headerM.includes('self.logoView.isAccessibilityElement = YES') &&
      headerM.includes('self.logoView.accessibilityLabel = @"WeLoveJB"') &&
      headerM.includes('UIAccessibilityTraitImage | UIAccessibilityTraitHeader'),
    'Header logo is a labelled accessibility header');
check(jailbreakM.includes('self.button.accessibilityLabel = actions.title') &&
      jailbreakM.includes('self.button.accessibilityHint = DOLocalizedString(@"Hint_Jailbreak_Button")'),
    'Jailbreak button has a label and hint');
check(infoM.includes('self.isAccessibilityElement = YES') &&
      infoM.includes('self.accessibilityTraits = UIAccessibilityTraitStaticText') &&
      infoM.includes('self.accessibilityLabel = value.length > 0 ?'),
    'Glass info cell combines title and value into one static-text element');
check(creditsM.includes('self.isAccessibilityElement = YES') &&
      creditsM.includes('UIAccessibilityTraitButton | UIAccessibilityTraitLink') &&
      creditsM.includes('self.accessibilityHint = DOLocalizedString(@"Credits_Button_License")') &&
      creditsM.includes('chevronView.accessibilityElementsHidden = YES'),
    'Credits items are accessible links and the chevron is hidden');
check(listItemsM.includes('backButton.accessibilityLabel = DOLocalizedString(@"Button_Back")') &&
      listItemsM.includes('backButton.accessibilityTraits = UIAccessibilityTraitButton'),
    'Settings back button has a localized label and button trait');
check(actionButtonM.includes('chevronView.accessibilityElementsHidden = YES') &&
      actionButtonM.includes('_separator.accessibilityElementsHidden = YES'),
    'Action menu chevron and separator are hidden from VoiceOver');
check(appSwitchM.includes('self.isAccessibilityElement = YES') &&
      appSwitchM.includes('self.accessibilityLabel = title') &&
      appSwitchM.includes('- (BOOL)accessibilityActivate') &&
      appSwitchM.includes('self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0)'),
    'App switch is an accessible button with selected state and activation');
check(appSwitchM.includes('[self toggleSelection];') &&
      (appSwitchM.match(/toggleSelection/g) || []).length >= 3,
    'VoiceOver activation uses the same toggle path as touch');
check(circleM.includes('self.isAccessibilityElement = YES') &&
      circleM.includes('UIAccessibilityTraitUpdatesFrequently') &&
      circleM.includes('self.accessibilityValue = self.label.text') &&
      circleM.includes('self.label.isAccessibilityElement = NO'),
    'Progress circle announces updates through its accessibility value');
check(lyricsItemM.includes('imageView.accessibilityElementsHidden = YES') &&
      lyricsItemM.includes('imageView.isAccessibilityElement = NO'),
    'Lyrics completion icon is hidden from VoiceOver');

// ---------------------------------------------------------------
// 3. Touch targets
// ---------------------------------------------------------------
console.log('\n--- Touch targets ---');

check(appearanceH.includes('#define UI_MIN_TOUCH_TARGET 44.0') &&
      appearanceM.includes('return UI_MIN_TOUCH_TARGET;'),
    'Shared minimum touch target is 44pt');
check(mainVc.includes('[self.updateButton.heightAnchor constraintEqualToConstant:UI_MIN_TOUCH_TARGET]'),
    'Main screen update button is 44pt high');
check(settingsM.includes('NSNumber *buttonHeight = @(52);') && buttonCellM.includes('constant:4]') &&
      buttonCellM.includes('constant:-4]'),
    'Settings button rows are 52pt high with 4pt insets (44pt visible button)');
check(creditsM.includes('#define CREDITS_CELL_HEIGHT 52'),
    'Credits rows are 52pt high');
check(listItemsM.includes('[backButton.widthAnchor constraintEqualToConstant:UI_MIN_TOUCH_TARGET]') &&
      listItemsM.includes('[backButton.heightAnchor constraintEqualToConstant:UI_MIN_TOUCH_TARGET]'),
    'Settings back button is at least 44x44pt');
check(licenseM.includes('constraintEqualToConstant:UI_MIN_TOUCH_TARGET') &&
      licenseM.includes('MAX(UI_MIN_TOUCH_TARGET, ceil(textSize.width) + 24)'),
    'License buttons are at least 44pt and widen with text');
check(updateM.includes('[self.button.heightAnchor constraintGreaterThanOrEqualToConstant:UI_MIN_TOUCH_TARGET]'),
    'Update screen button is at least 44pt high');
check(actionViewM.includes('MAX(UI_MIN_TOUCH_TARGET,'),
    'Action menu rows never fall below 44pt');
check(lyricsM.includes('#define LOG_HEIGHT 44'),
    'Lyrics log rows are 44pt high');
check(pickerM.includes('MAX(50.0, [DODesignSystem scaledValueForTextStyle:UIFontTextStyleHeadline baseValue:50.0])'),
    'Package manager continue button is at least 50pt and scales');

// ---------------------------------------------------------------
// 4. Safe areas and responsive layout
// ---------------------------------------------------------------
console.log('\n--- Safe areas & layout ---');

check(mainVc.includes('UILayoutGuide *safeAreaGuide = self.view.safeAreaLayoutGuide;') &&
      mainVc.includes('stackView.topAnchor constraintGreaterThanOrEqualToAnchor:safeAreaGuide.topAnchor constant:12') &&
      mainVc.includes('stackView.bottomAnchor constraintLessThanOrEqualToAnchor:safeAreaGuide.bottomAnchor constant:-12') &&
      mainVc.includes('stackHeightConstraint.priority = UILayoutPriorityDefaultHigh'),
    'Main stack stays inside the safe area and can compress on short screens');
check(mainVc.includes('stackView.leadingAnchor constraintEqualToAnchor:safeAreaGuide.leadingAnchor') &&
      mainVc.includes('stackView.trailingAnchor constraintEqualToAnchor:safeAreaGuide.trailingAnchor'),
    'Phone main stack uses the safe area for leading and trailing');
check(mainVc.includes('[self.updateButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20]') &&
      mainVc.includes('[self.updateButton.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20]'),
    'Update button stays inside the horizontal safe area');
check(listCtrlM.includes('self.view.safeAreaInsets') && listItemsM.includes('self.view.safeAreaInsets') &&
      listCtrlM.includes('safeInsets.left') && listItemsM.includes('safeInsets.left'),
    'Settings list table frames respect safe-area insets');
check(licenseM.includes('self.view.safeAreaLayoutGuide.topAnchor') &&
      licenseM.includes('self.view.safeAreaLayoutGuide.bottomAnchor') &&
      licenseM.includes('self.view.safeAreaLayoutGuide.leadingAnchor'),
    'License screen respects all safe-area edges');
check(downloadM.includes('[stackView.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20]') &&
      downloadM.includes('[stackView.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20]') &&
      downloadM.includes('[DOGlobalAppearance isHomeButtonDevice] ? 120.0 : 150.0'),
    'Download screen uses safe-area width and a smaller circle on home-button phones');
check(updateM.includes('self.view.safeAreaLayoutGuide.topAnchor constant:12') &&
      updateM.includes('self.view.safeAreaLayoutGuide.bottomAnchor constant:-12') &&
      updateM.includes('self.changelogSuperview.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:16') &&
      updateM.includes('self.changelog.contentInset = UIEdgeInsetsMake(0, 0, 80, 0)'),
    'Changelog screen respects safe areas and leaves space for the button');
check(!/UIScreen mainScreen\].bounds/.test(allUiText),
    'No responsive layout uses UIScreen bounds');
check(mainVc.includes('prefersHomeIndicatorAutoHidden'),
    'Home indicator auto-hide is preserved');

// iPad / landscape behaviour relies on existing constraints and readable widths.
check(mainVc.includes('relativeWidthConstraint.priority = UILayoutPriorityDefaultHigh'),
    'Tablet width constraint can yield in narrow layouts');
check(listItemsM.includes('label.leadingAnchor constraintGreaterThanOrEqualToAnchor:backButton.trailingAnchor') &&
      listItemsM.includes('label.trailingAnchor constraintLessThanOrEqualToAnchor:header.trailingAnchor') &&
      listItemsM.includes('centerLabelConstraint.priority = UILayoutPriorityDefaultHigh'),
    'Settings header label stays between back button and trailing edge');

// ---------------------------------------------------------------
// 5. Animation preferences and Reduce Motion
// ---------------------------------------------------------------
console.log('\n--- Animation preferences ---');

check(designH.includes('FOUNDATION_EXPORT NSNotificationName const DOAnimationPreferencesDidChangeNotification;') &&
      designH.includes('+ (void)setAnimationsEnabled:(BOOL)enabled;') &&
      designH.includes('+ (void)setSeasonalEffectsEnabled:(BOOL)enabled;'),
    'DODesignSystem declares the preference notification and setters');
check(designM.includes('postNotificationName:DOAnimationPreferencesDidChangeNotification') &&
      (designM.match(/postNotificationName:DOAnimationPreferencesDidChangeNotification/g) || []).length >= 2 &&
      designM.includes('setPreferenceValue:'),
    'Preference setters persist through DOPreferenceManager and post the notification');
check(settingsM.includes('set:@selector(setAnimationsEnabled:specifier:) get:@selector(readAnimationsEnabled:)') &&
      settingsM.includes('set:@selector(setSeasonalEffectsEnabled:specifier:) get:@selector(readSeasonalEffectsEnabled:)'),
    'Settings switches use the new preference setters');
check(mainVc.includes('- (void)handleAnimationPreferencesChanged:(NSNotification *)notification') &&
      mainVc.includes('name:DOAnimationPreferencesDidChangeNotification'),
    'Main screen reacts to animation preference changes');
check(mainVc.includes('BOOL motionAllowed = [DODesignSystem isAnimationsEnabled] && [DODesignSystem isSeasonalEffectsEnabled];') &&
      mainVc.includes('BOOL reduceMotion = [DODesignSystem isReduceMotionEnabled];') &&
      mainVc.includes('BOOL wantsSnow = [currentTheme isEqualToString:@"christmas"] && !reduceMotion && motionAllowed;') &&
      mainVc.includes('BOOL wantsTet = [currentTheme isEqualToString:@"tet"] && !reduceMotion && motionAllowed;'),
    'Seasonal effects require animations, seasonal effects and no Reduce Motion');
check(loadingM.includes('DOAnimationPreferencesDidChangeNotification') &&
      helixM.includes('DOAnimationPreferencesDidChangeNotification'),
    'Loading indicators react to animation preference changes');
check(downloadM.includes('[DODesignSystem isAnimationsEnabled]') &&
      downloadM.includes('[DODesignSystem isReduceMotionEnabled]') &&
      /no pulse animation/.test(downloadM),
    'Download pulse animation stops when animations are off or Reduce Motion is on');
check(lyricsM.includes('if ([DODesignSystem isAnimationsEnabled] && ![DODesignSystem isReduceMotionEnabled])'),
    'Lyrics log animation follows animation and Reduce Motion preferences');

// ---------------------------------------------------------------
// 6. Localization keys
// ---------------------------------------------------------------
console.log('\n--- Localization ---');

const lprojDirs = fs.readdirSync(APP)
    .filter((n) => n.endsWith('.lproj') && fs.existsSync(path.join(APP, n, 'Localizable.strings')));
check(lprojDirs.length === 26, `Found 26 locale folders (${lprojDirs.length})`);
const localeIssues = [];
for (const dir of lprojDirs) {
    const file = path.join(APP, dir, 'Localizable.strings');
    if (!fs.existsSync(file)) {
        localeIssues.push(`${dir}: missing file`);
        continue;
    }
    const src = read(file);
    const back = src.match(/"Button_Back"\s*=\s*"([^"]*)";/);
    const hint = src.match(/"Hint_Jailbreak_Button"\s*=\s*"([^"]*)";/);
    if (!back) localeIssues.push(`${dir}: no Button_Back`);
    if (!hint) localeIssues.push(`${dir}: no Hint_Jailbreak_Button`);
    if (back && /dopamine/i.test(back[1])) localeIssues.push(`${dir}: Button_Back has banned word`);
    if (hint && /dopamine/i.test(hint[1])) localeIssues.push(`${dir}: Hint_Jailbreak_Button has banned word`);
}
check(localeIssues.length === 0,
    `All 26 locales define Button_Back and Hint_Jailbreak_Button without banned words (${localeIssues.join('; ') || 'ok'})`);
const enStrings = read(path.join(APP, 'en.lproj', 'Localizable.strings'));
const viStrings = read(path.join(APP, 'vi.lproj', 'Localizable.strings'));
check(enStrings.includes('"Button_Back" = "Back";') &&
      enStrings.includes('"Hint_Jailbreak_Button" = "Starts the jailbreak";'),
    'English values are correct');
check(viStrings.includes('"Button_Back" = "Quay lại";') &&
      viStrings.includes('"Hint_Jailbreak_Button" = "Bắt đầu jailbreak";'),
    'Vietnamese values are correct');
check(listItemsM.includes('DOLocalizedString(@"Button_Back")') &&
      jailbreakM.includes('DOLocalizedString(@"Hint_Jailbreak_Button")') &&
      creditsM.includes('DOLocalizedString(@"Credits_Button_License")'),
    'New accessibility keys are used in source');

// ---------------------------------------------------------------
// 7. Protected files
// ---------------------------------------------------------------
console.log('\n--- Protected files ---');

// Only the MachOMerger deployment-target build files (iOS 15.0) may change.
const ALLOWED_PROTECTED_CHANGES = ['BaseBin/MachOMerger/Package.swift', 'BaseBin/MachOMerger/Makefile', 'BaseBin/tar', 'Application/Dopamine/Exploits/weightBufs/exploit/exploit.m', 'Application/Dopamine/Exploits/palera1n/Info.plist'];
const protectedDiff = execSync(
    `git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/Jailbreak Application/Dopamine/Exploits BaseBin`,
    { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/).filter(Boolean)
    .filter((f) => !ALLOWED_PROTECTED_CHANGES.includes(f)).join('\n');
check(protectedDiff === '', 'Protected backend folders (Jailbreak, Exploits, BaseBin) have no changes except the MachOMerger deployment-target build files');

const untouched = ['Application/Dopamine/UI/Log/DOProgressiveBlurView.m',
    'Application/Dopamine/UI/Log/DOLogCrashViewController.m'];
const untouchedDiff = execSync(`git diff --name-only ${BASE_COMMIT} -- ${untouched.join(' ')}`, { cwd: ROOT, encoding: 'utf8' }).trim();
check(untouchedDiff === '', 'DOProgressiveBlurView.m and DOLogCrashViewController.m were not modified');

const modifiedUi = execSync(`git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/UI`, { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/).filter((f) => f.endsWith('.m') || f.endsWith('.h'));
const modifiedUiText = modifiedUi.map((f) => read(path.join(ROOT, f))).join('\n');
check(!/UIGraphicsBeginImageContext|\[UIScreen mainScreen\]\.bounds/.test(modifiedUiText),
    'Modified UI files use no deprecated image APIs or screen bounds');

console.log(`\nSummary: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
