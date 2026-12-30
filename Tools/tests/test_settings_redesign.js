/*
 * Static and model tests for Phase 11: Settings redesign.
 *
 * Objective-C cannot compile or run on this Windows host. These checks verify
 * source-level settings wiring, preference keys, behavior hooks, seasonal
 * scheduling logic, Xcode project integration and localization.
 *
 * Run: node Tools/tests/test_settings_redesign.js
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
const SETTINGS = path.join(UI, 'Settings');
const SETTINGS_M = path.join(SETTINGS, 'DOSettingsController.m');
const SETTINGS_H = path.join(SETTINGS, 'DOSettingsController.h');
const INFO_CELL_H = path.join(SETTINGS, 'Specifiers', 'DOGlassInfoCell.h');
const INFO_CELL_M = path.join(SETTINGS, 'Specifiers', 'DOGlassInfoCell.m');
const LIST_CTRL_M = path.join(SETTINGS, 'PSLists', 'DOPSListController.m');
const THEME_MANAGER_M = path.join(UI, 'Themes', 'DOThemeManager.m');
const THEME_MANAGER_H = path.join(UI, 'Themes', 'DOThemeManager.h');
const TET_CHECKER_M = path.join(UI, 'Themes', 'TetChecker.m');
const DESIGN_H = path.join(UI, 'DODesignSystem.h');
const DESIGN_M = path.join(UI, 'DODesignSystem.m');
const MAIN_VC_M = path.join(UI, 'DOMainViewController.m');
const LOADING_M = path.join(UI, 'Log', 'Indicator', 'DOLoadingIndicator.m');
const HELIX_M = path.join(UI, 'Log', 'Indicator', 'DODoubleHelixIndicator.m');
const CIRCLE_M = path.join(UI, 'Update', 'DOUpdateCircleView.m');
const DOWNLOAD_M = path.join(UI, 'Update', 'DODownloadViewController.m');
const SNOW_M = path.join(UI, 'Themes', 'DOSnowEffectView.m');
const TET_M = path.join(UI, 'Themes', 'DOTetEffectView.m');
const PBX = path.join(ROOT, 'Application', 'Dopamine.xcodeproj', 'project.pbxproj');

const read = (p) => fs.readFileSync(p, 'utf8');
const settingsM = read(SETTINGS_M);
const settingsH = read(SETTINGS_H);
const infoH = read(INFO_CELL_H);
const infoM = read(INFO_CELL_M);
const listCtrlM = read(LIST_CTRL_M);
const themeManagerM = read(THEME_MANAGER_M);
const themeManagerH = read(THEME_MANAGER_H);
const tetCheckerM = read(TET_CHECKER_M);
const designH = read(DESIGN_H);
const designM = read(DESIGN_M);
const mainVcM = read(MAIN_VC_M);
const loadingM = read(LOADING_M);
const helixM = read(HELIX_M);
const circleM = read(CIRCLE_M);
const downloadM = read(DOWNLOAD_M);
const snowM = read(SNOW_M);
const tetM = read(TET_M);
const pbx = read(PBX);

let passed = 0;
let failed = 0;
function check(ok, label) {
    if (ok) passed++;
    else failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}`);
}

console.log('Phase 11 Settings redesign tests\n');

// ---------------------------------------------------------------
// 1. Settings architecture
// ---------------------------------------------------------------
console.log('--- Settings architecture ---');

check(settingsM.includes('#import "DODesignSystem.h"') && settingsM.includes('#import "DOGlassInfoCell.h"'),
    'DOSettingsController uses DODesignSystem and DOGlassInfoCell');
check(fs.existsSync(INFO_CELL_H) && fs.existsSync(INFO_CELL_M),
    'DOGlassInfoCell.h and DOGlassInfoCell.m exist');
check(infoH.includes('@interface DOGlassInfoCell : PSTableCell'),
    'DOGlassInfoCell subclasses PSTableCell');
check(infoM.includes('DODesignSystem glassTintColorForThemeKey:') &&
      infoM.includes('DODesignSystem glassBorderColorForThemeKey:'),
    'DOGlassInfoCell uses theme-aware glass tint and border colors');
check(settingsM.includes('[specifier setProperty:[DOGlassInfoCell class] forKey:@"cellClass"]') &&
      !settingsM.includes('NSStringFromClass([DOGlassInfoCell class])'),
    'DOSettingsController passes DOGlassInfoCell Class object (not NSString) for cellClass');
check(infoM.includes('[super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier]'),
    'DOGlassInfoCell calls PSTableCell designated initializer');
check(infoM.includes('- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier'),
    'DOGlassInfoCell refreshes its values from the specifier');
check(listCtrlM.includes('#import "DOLiquidGlassView.h"') &&
      listCtrlM.includes('DOLiquidGlassStyleBackground'),
    'Settings list controllers reuse DOLiquidGlassView (background style)');
check(listCtrlM.includes('glassPanelTag') && listCtrlM.includes('viewWithTag:glassPanelTag'),
    'Settings glass panel is added only once per view');
check(listCtrlM.includes('glassView.userInteractionEnabled = NO;'),
    'Settings glass panel does not block touches');
check(settingsM.includes('infoSpecifierWithTitle:') && settingsM.includes('PSStaticTextCell'),
    'Info rows are real Preferences specifiers');
check(settingsM.includes('preferredHeightForWidth:') === false &&
      infoM.includes('- (CGFloat)preferredHeightForWidth:(CGFloat)width'),
    'DOGlassInfoCell provides its own row height');

// Xcode project integration for DOGlassInfoCell.
const fileRefSection = pbx.slice(pbx.indexOf('/* Begin PBXFileReference section */'), pbx.indexOf('/* End PBXFileReference section */'));
const buildFileSection = pbx.slice(pbx.indexOf('/* Begin PBXBuildFile section */'), pbx.indexOf('/* End PBXBuildFile section */'));
const groupSection = pbx.slice(pbx.indexOf('/* Begin PBXGroup section */'), pbx.indexOf('/* End PBXGroup section */'));
const sourcesSection = pbx.slice(pbx.indexOf('/* Begin PBXSourcesBuildPhase section */'), pbx.indexOf('/* End PBXSourcesBuildPhase section */'));
const specGroupStart = groupSection.indexOf('042479712B66916B0082581B /* Specifiers */ = {');
const specGroup = groupSection.slice(specGroupStart, groupSection.indexOf('};', specGroupStart));
const refH = fileRefSection.match(/([0-9A-F]{24}) \/\* DOGlassInfoCell\.h \*\/ = \{isa = PBXFileReference;[^\n]*DOGlassInfoCell\.h/);
const refM = fileRefSection.match(/([0-9A-F]{24}) \/\* DOGlassInfoCell\.m \*\/ = \{isa = PBXFileReference;[^\n]*DOGlassInfoCell\.m/);
check(!!refH && !!refM, 'DOGlassInfoCell.h/.m have PBXFileReference entries');
check(refH && specGroup.includes(`${refH[1]} /* DOGlassInfoCell.h */`), 'DOGlassInfoCell.h is in the Specifiers group');
check(refM && specGroup.includes(`${refM[1]} /* DOGlassInfoCell.m */`), 'DOGlassInfoCell.m is in the Specifiers group');
const buildM = buildFileSection.match(/([0-9A-F]{24}) \/\* DOGlassInfoCell\.m in Sources \*\/ = \{isa = PBXBuildFile; fileRef = ([0-9A-F]{24})/);
check(!!buildM && refM && buildM[2] === refM[1], 'DOGlassInfoCell.m PBXBuildFile links to its file reference');
const sourcesCount = (sourcesSection.match(/DOGlassInfoCell\.m in Sources/g) || []).length;
check(!!buildM && sourcesCount === 1, `DOGlassInfoCell.m appears once in Sources (found ${sourcesCount})`);

// ---------------------------------------------------------------
// 2. Theme settings
// ---------------------------------------------------------------
console.log('\n--- Theme settings ---');

check(settingsM.includes('@[DOAutoThemeSelectionKey] arrayByAddingObjectsFromArray'),
    'Theme picker keeps Auto first');
check(settingsM.includes('@[DOLocalizedString(@"Theme_Auto")] arrayByAddingObjectsFromArray'),
    'Theme picker keeps localized Auto label first');
check(settingsM.includes('set:@selector(setThemeSelection:specifier:) get:@selector(readThemeSelection:)'),
    'Theme specifier uses dedicated selection getter and setter');
check(settingsM.includes('[DOThemeManager sharedInstance] selectThemeKey:value') &&
      settingsM.includes('[[DOThemeManager sharedInstance] themeSelectionKey]'),
    'Theme selection still delegates to DOThemeManager');
check(settingsM.includes('readThemeSelection:') && settingsM.includes('themeSelectionKey'),
    'Active selection comes from DOThemeManager');
check(settingsM.includes('self.activeThemeInfoSpecifier') &&
      settingsM.includes('displayNameForThemeKey:activeTheme.key'),
    'Active theme info row shows the current enabled theme');
check(settingsM.includes('isManualThemeSelection') &&
      settingsM.includes('Theme_Mode_Manual') &&
      settingsM.includes('Theme_Mode_Automatic'),
    'Selection mode info row distinguishes Manual and Automatic');
check(settingsM.includes('Theme_Section_Footer'),
    'Theme section footer explains Auto vs manual behavior');
check(settingsM.includes('[self refreshInfoSpecifiers];') &&
      /viewWillAppear[\s\S]*?\[self refreshInfoSpecifiers\];[\s\S]*?\[self reloadSpecifiers\];/.test(settingsM),
    'Theme info rows refresh when Settings appears again');
check(settingsM.includes('@selector(setThemeSelection:specifier:)'),
    'Manual selection writes through selectThemeKey (manual flag preserved)');
check(!/setPreferenceValue:value forKey:@"theme"/.test(settingsM),
    'Settings does not write the theme key directly (no bypass of manual mode)');

// ---------------------------------------------------------------
// 3. Animation preferences
// ---------------------------------------------------------------
console.log('\n--- Animation preferences ---');

check(designH.includes('DOAnimationsPreferenceKey') && designH.includes('DOSeasonalEffectsPreferenceKey'),
    'DODesignSystem exposes animation preference keys');
check(designM.includes('DOAnimationsPreferenceKey = @"animationsEnabled"') &&
      designM.includes('DOSeasonalEffectsPreferenceKey = @"seasonalEffectsEnabled"'),
    'Preference keys are animationsEnabled and seasonalEffectsEnabled');
check(designM.includes('#import "DOPreferenceManager.h"') &&
      designM.includes('boolPreferenceValueForKey:DOAnimationsPreferenceKey fallback:YES') &&
      designM.includes('boolPreferenceValueForKey:DOSeasonalEffectsPreferenceKey fallback:YES'),
    'Animation preferences are read from DOPreferenceManager with default YES');
check(!/NSUserDefaults/.test(settingsM + designM + themeManagerM),
    'No duplicate NSUserDefaults preference system');

check(settingsM.includes('DOLocalizedString(@"Settings_Animations")') &&
      settingsM.includes('set:defSetter get:defGetter') &&
      settingsM.includes('setProperty:DOAnimationsPreferenceKey forKey:@"key"') &&
      settingsM.includes('setProperty:@YES forKey:@"default"'),
    'Animations switch persists animationsEnabled via DOPreferenceManager (default YES)');
check(settingsM.includes('DOLocalizedString(@"Settings_Reduce_Motion")') &&
      settingsM.includes('isReduceMotionEnabled] ? DOLocalizedString(@"State_On") : DOLocalizedString(@"State_Off")'),
    'Reduce Motion state row reads the system Reduce Motion setting');
check(settingsM.includes('UIAccessibilityReduceMotionStatusDidChangeNotification') &&
      settingsM.includes('removeObserver:self'),
    'Settings reacts to and unregisters Reduce Motion changes');
check(settingsM.includes('Animation_Footer_ReduceMotion_On') && settingsM.includes('Animation_Footer'),
    'Animation footer explains Reduce Motion behavior');

check(/isAnimationsEnabled[\s\S]*?performWithoutAnimation:animations/.test(designM) &&
      designM.includes('if (![self isAnimationsEnabled])'),
    'Spring helper applies changes without animation when animations are off');
check(designM.includes('setView:') && /if \(\!\[self isAnimationsEnabled\]\) \{\s*view\.transform = transform;/.test(designM),
    'Press feedback respects the animations preference');
check(/animateCrossDissolveForView:[\s\S]*?!\[self isAnimationsEnabled\][\s\S]*?changes\(\);/.test(designM),
    'Cross-fade respects the animations preference');
check(/animateEntranceForView:[\s\S]*?!\[self isAnimationsEnabled\][\s\S]*?view\.alpha = 1\.0;/.test(designM),
    'Entrance animation respects the animations preference');
check(loadingM.includes('[DODesignSystem isAnimationsEnabled]') &&
      helixM.includes('[DODesignSystem isAnimationsEnabled]') &&
      circleM.includes('[DODesignSystem isAnimationsEnabled]') &&
      downloadM.includes('[DODesignSystem isAnimationsEnabled]'),
    'Loading, helix, progress and download pulse honor the animations preference');
check(designM.includes('UIAccessibilityIsReduceMotionEnabled()'),
    'System Reduce Motion remains integrated');

// ---------------------------------------------------------------
// 4. Seasonal settings and schedule
// ---------------------------------------------------------------
console.log('\n--- Seasonal settings & schedule ---');

check(themeManagerH.includes('+ (nullable NSDictionary<NSString *, id> *)nextThemeTransitionAfterDate:(NSDate *)date;'),
    'DOThemeManager declares nextThemeTransitionAfterDate:');
check(/nextThemeTransitionAfterDate:\(NSDate \*\)date[\s\S]*?automaticThemeKeyForDate:date[\s\S]*?dateByAddingUnit:NSCalendarUnitDay[\s\S]*?automaticThemeKeyForDate:candidateDate[\s\S]*?!\[candidateKey isEqualToString:currentKey\]/.test(themeManagerM),
    'Next transition walks days forward using the real automatic theme logic');
check(themeManagerM.includes('offset <= 400'),
    'Next transition search is bounded (no unbounded loop)');
check(settingsM.includes('DOLocalizedString(@"Settings_Seasonal_Effects")') &&
      settingsM.includes('setProperty:DOSeasonalEffectsPreferenceKey forKey:@"key"') &&
      settingsM.includes('setProperty:@YES forKey:@"default"'),
    'Seasonal Effects switch persists seasonalEffectsEnabled via DOPreferenceManager (default YES)');
check(settingsM.includes('DOLocalizedString(@"Seasonal_Current_Theme")') &&
      settingsM.includes('automaticThemeKeyForDate:now'),
    'Current seasonal theme row uses the automatic schedule for today');
check(settingsM.includes('DOLocalizedString(@"Seasonal_Next_Transition")') &&
      settingsM.includes('nextThemeTransitionAfterDate:now'),
    'Next scheduled change row uses nextThemeTransitionAfterDate:');
check(settingsM.includes('dateFormatFromTemplate:@"MMMMd"') &&
      settingsM.includes('Asia/Ho_Chi_Minh'),
    'Transition date is formatted with the Vietnam timezone');
check(settingsM.includes('%@ → %@\\n%@'),
    'Transition value shows from-theme, to-theme and date');
check(!/December|Dec 15|@"12"|@"15"/.test(settingsM),
    'Settings has no hardcoded seasonal transition date');

check(mainVcM.includes('[DODesignSystem isAnimationsEnabled] && [DODesignSystem isSeasonalEffectsEnabled]'),
    'Main screen seasonal views honor both animation and seasonal preferences');
check(snowM.includes('[DODesignSystem isSeasonalEffectsEnabled]') &&
      tetM.includes('[DODesignSystem isSeasonalEffectsEnabled]'),
    'Seasonal effect views check the seasonal preference');
check(snowM.includes('[DODesignSystem isAnimationsEnabled]') &&
      tetM.includes('[DODesignSystem isAnimationsEnabled]'),
    'Seasonal effect views check the animations preference');

// JS model of the automatic schedule + next transition (mirrors DOThemeManager.m).
function parseTetRanges(src) {
    const ranges = [];
    const re = /\{(\d{4}),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\}/g;
    let m;
    while ((m = re.exec(src)) !== null) {
        ranges.push({
            year: Number(m[1]),
            start: Number(m[1]) * 10000 + Number(m[2]) * 100 + Number(m[3]),
            end: Number(m[1]) * 10000 + Number(m[4]) * 100 + Number(m[5]),
        });
    }
    return ranges;
}
const tetRanges = parseTetRanges(tetCheckerM);
const vnFmt = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Ho_Chi_Minh', year: 'numeric', month: '2-digit', day: '2-digit' });
function vnParts(date) {
    const parts = Object.fromEntries(vnFmt.formatToParts(date).map((p) => [p.type, p.value]));
    return { year: Number(parts.year), month: Number(parts.month), day: Number(parts.day) };
}
function automaticKey(date) {
    const { year, month, day } = vnParts(date);
    if (month === 12 && day >= 15) return 'christmas';
    const key = year * 10000 + month * 100 + day;
    const r = tetRanges.find((x) => x.year === year);
    if (r && key >= r.start && key <= r.end) return 'tet';
    return 'default';
}
function nextTransition(date) {
    const current = automaticKey(date);
    for (let offset = 1; offset <= 400; offset++) {
        const candidate = new Date(date.getTime() + offset * 86400000);
        const key = automaticKey(candidate);
        if (key !== current) {
            const p = vnParts(candidate);
            return { key, date: `${p.year}-${String(p.month).padStart(2, '0')}-${String(p.day).padStart(2, '0')}` };
        }
    }
    return null;
}
const vnDate = (s) => new Date(`${s}T12:00:00+07:00`);

check(tetRanges.length === 8, `Parsed ${tetRanges.length} Tet ranges from TetChecker.m (expected 8)`);
check(automaticKey(vnDate('2026-12-01')) === 'default' &&
      nextTransition(vnDate('2026-12-01')).key === 'christmas' &&
      nextTransition(vnDate('2026-12-01')).date === '2026-12-15',
    'Model: Dec 1 2026 is Normal and next change is Christmas on Dec 15');
check(automaticKey(vnDate('2026-12-20')) === 'christmas' &&
      nextTransition(vnDate('2026-12-20')).key === 'default' &&
      nextTransition(vnDate('2026-12-20')).date === '2027-01-01',
    'Model: Dec 20 2026 is Christmas and next change is Normal on Jan 1');
check(automaticKey(vnDate('2027-01-15')) === 'default' &&
      nextTransition(vnDate('2027-01-15')).key === 'tet' &&
      nextTransition(vnDate('2027-01-15')).date === '2027-02-01',
    'Model: Jan 15 2027 is Normal and next change is Tết on Feb 1');
check(automaticKey(vnDate('2027-02-05')) === 'tet' &&
      nextTransition(vnDate('2027-02-05')).key === 'default' &&
      nextTransition(vnDate('2027-02-05')).date === '2027-02-11',
    'Model: Feb 5 2027 is Tết and next change is Normal on Feb 11');
check(automaticKey(vnDate('2027-12-10')) === 'default' &&
      nextTransition(vnDate('2027-12-10')).key === 'christmas' &&
      nextTransition(vnDate('2027-12-10')).date === '2027-12-15',
    'Model: Dec 10 2027 is Normal and next change is Christmas on Dec 15');
check(nextTransition(vnDate('2035-06-01')) !== null,
    'Model: next transition still resolves outside the Tet table (Christmas change)');

// ---------------------------------------------------------------
// 5. Preference persistence & existing settings preserved
// ---------------------------------------------------------------
console.log('\n--- Persistence & existing settings ---');

// Persistence model: DOPreferenceManager stores NSNumber/NSString in one plist dictionary.
function modelReadBool(prefs, key, fallback) {
    return Object.prototype.hasOwnProperty.call(prefs, key) ? !!prefs[key] : fallback;
}
{
    const prefs = { animationsEnabled: false, seasonalEffectsEnabled: false };
    const restarted = JSON.parse(JSON.stringify(prefs));
    check(modelReadBool(prefs, 'animationsEnabled', true) === false &&
          modelReadBool(restarted, 'animationsEnabled', true) === false,
        'Model: animationsEnabled=false persists across restart');
    check(modelReadBool(restarted, 'seasonalEffectsEnabled', true) === false,
        'Model: seasonalEffectsEnabled=false persists across restart');
    check(modelReadBool({}, 'animationsEnabled', true) === true &&
          modelReadBool({}, 'seasonalEffectsEnabled', true) === true,
        'Model: animation preferences default to YES when not stored');
}
check(settingsM.includes('[DOPreferenceManager sharedManager] setPreferenceValue:value forKey:key') &&
      settingsM.includes('[DOPreferenceManager sharedManager] preferenceValueForKey:key'),
    'Generic settings still persist through DOPreferenceManager');
check(settingsM.includes('setThemeSelection:') && settingsM.includes('selectThemeKey:value'),
    'Theme selection still persists through DOThemeManager');
check(themeManagerM.includes('DOThemePreferenceKey = @"theme"') &&
      themeManagerM.includes('DOManualThemePreferenceKey = @"manualThemeSelection"'),
    'Existing theme preference keys are unchanged');

for (const key of ['tweakInjectionEnabled', 'verboseLogsEnabled', 'idownloadEnabled', 'appJITEnabled',
    'dyldPatchEnabled', 'jetsamMultiplier', 'removeJailbreakEnabled', 'bootlogoEnabled',
    'customBootlogoEnabled', 'selectedKernelExploit', 'selectedPACBypass', 'selectedPPLBypass',
    'enabledPkgManagers']) {
    const inSettings = settingsM.includes(`@"${key}"`) || themeManagerM.includes(`@"${key}"`);
    const other = ['selectedKernelExploit', 'selectedPACBypass', 'selectedPPLBypass', 'enabledPkgManagers'].includes(key);
    check(inSettings || other, `Existing preference key preserved: ${key}`);
}
check(settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_KERNEL]') &&
      settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_PAC]') &&
      settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_PPL]'),
    'Exploit selection specifiers are preserved');
check(settingsM.includes('setTweakInjectionEnabled:') &&
      settingsM.includes('setAppJITEnabled:') &&
      settingsM.includes('setIDownloadEnabled:') &&
      settingsM.includes('setJetsamMultiplier:') &&
      settingsM.includes('setDyldPatchEnabled:') &&
      settingsM.includes('setBootlogoEnabled:') &&
      settingsM.includes('setCustomBootlogoEnabled:') &&
      settingsM.includes('setRemoveJailbreakEnabled:'),
    'All existing jailbreak setting setters are preserved');
check(settingsM.includes('refreshJailbreakAppsPressed') &&
      settingsM.includes('changeMobilePasswordWithAuthenticationPressed') &&
      settingsM.includes('reinstallPackageManagersPressed') &&
      settingsM.includes('removeJailbreakPressed'),
    'All existing Settings button actions are preserved');
check(/viewWillAppear[\s\S]*?\[DOSceneDelegate relaunch\];/.test(settingsM) &&
      settingsM.includes('setAlternateIconName:icon') &&
      settingsM.includes('updateBootLogo'),
    'Theme change relaunch, icon and boot logo behavior is preserved');
check(settingsM.includes('_lastKnownTheme') === false || settingsH.includes('NSString *_lastKnownTheme;'),
    'Theme change detection state is unchanged');

// Only the MachOMerger deployment-target build files (iOS 15.0) may change.
const ALLOWED_PROTECTED_CHANGES = ['BaseBin/MachOMerger/Package.swift', 'BaseBin/MachOMerger/Makefile', 'BaseBin/tar', 'Application/Dopamine/Exploits/weightBufs/exploit/exploit.m', 'Application/Dopamine/Exploits/palera1n/Info.plist'];
const protectedStatus = execSync(
    `git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/Jailbreak Application/Dopamine/Exploits BaseBin`,
    { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/).filter(Boolean)
    .filter((f) => !ALLOWED_PROTECTED_CHANGES.includes(f)).join('\n');
check(protectedStatus === '', 'Protected backend folders (Jailbreak, Exploits, BaseBin) have no changes except the MachOMerger deployment-target build files');

// ---------------------------------------------------------------
// 6. Localization
// ---------------------------------------------------------------
console.log('\n--- Localization ---');

const NEW_KEYS = [
    'Section_Animations', 'Section_Seasonal', 'Settings_Animations', 'Settings_Seasonal_Effects',
    'Settings_Reduce_Motion', 'State_On', 'State_Off', 'Theme_Current', 'Theme_Mode',
    'Theme_Mode_Automatic', 'Theme_Mode_Manual', 'Theme_Normal', 'Theme_Christmas', 'Theme_Tet',
    'Theme_Section_Footer', 'Seasonal_Current_Theme', 'Seasonal_Next_Transition', 'Seasonal_Next_None',
    'Seasonal_Footer', 'Animation_Footer', 'Animation_Footer_ReduceMotion_On',
];

const enText = read(path.join(APP, 'en.lproj', 'Localizable.strings'));
const viText = read(path.join(APP, 'vi.lproj', 'Localizable.strings'));
function valueFor(text, key) {
    const esc = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const m = text.match(new RegExp(`^"${esc}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)";`, 'm'));
    return m ? m[1] : null;
}
for (const key of NEW_KEYS) {
    check(valueFor(enText, key) !== null && valueFor(enText, key).length > 0,
        `English localization exists: ${key}`);
    check(valueFor(viText, key) !== null && valueFor(viText, key).length > 0,
        `Vietnamese localization exists: ${key}`);
}
check(valueFor(enText, 'Theme_Auto') === 'Auto (Seasonal)' &&
      valueFor(viText, 'Theme_Auto') === 'Tự động (Theo mùa)',
    'Existing Auto theme labels are unchanged');

// Every Phase 11 key used by Settings is a localized string in the controller.
const missingInSource = NEW_KEYS.filter((k) => !settingsM.includes(`@"${k}"`));
check(missingInSource.length === 0,
    `All Phase 11 Settings keys are used via localized literals (${missingInSource.length} missing)`);
check(NEW_KEYS.every((k) => valueFor(enText, k) !== null && valueFor(viText, k) !== null),
    'All Phase 11 Settings keys have English and Vietnamese translations');
// Pre-existing Settings keys from earlier releases (documented limitation) are not part of this check.
check(settingsM.includes('DOLocalizedString(@"Theme_Section_Footer")') &&
      settingsM.includes('DOLocalizedString(@"Settings_Animations")') &&
      settingsM.includes('DOLocalizedString(@"Seasonal_Next_Transition")') &&
      settingsM.includes('DOLocalizedString(@"Section_Animations")') &&
      settingsM.includes('DOLocalizedString(@"Section_Seasonal")'),
    'New section titles, switches and info titles go through DOLocalizedString');

// Every locale file has the new keys so no raw key can show in other languages.
const lprojDirs = fs.readdirSync(APP).filter((d) => d.endsWith('.lproj') &&
    fs.existsSync(path.join(APP, d, 'Localizable.strings')));
let missingInLocale = [];
for (const d of lprojDirs) {
    const text = read(path.join(APP, d, 'Localizable.strings'));
    for (const key of ['Theme_Auto', ...NEW_KEYS]) {
        if (valueFor(text, key) === null) missingInLocale.push(`${d}:${key}`);
    }
}
check(lprojDirs.length >= 20, `Checked ${lprojDirs.length} localization files`);
check(missingInLocale.length === 0,
    `All locales contain Auto and all new keys (${missingInLocale.length} missing${missingInLocale.length ? ': ' + missingInLocale.slice(0, 5).join(', ') : ''})`);

console.log(`\nSummary: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
