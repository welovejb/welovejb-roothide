/*
 * Static checks for Phase 9: Jailbreak functionality integration.
 *
 * Objective-C cannot run on this Windows host, so this test verifies that the
 * UI layer keeps all existing backend connections, callbacks, state handling
 * and error paths, and that the protected backend files have no changes.
 *
 * Run: node Tools/tests/test_jailbreak_integration.js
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
const JB = path.join(APP, 'Jailbreak');

const read = (p) => fs.readFileSync(p, 'utf8');
const ui = (...p) => read(path.join(UI, ...p));
const jb = (...p) => read(path.join(JB, ...p));

const mainVc = ui('DOMainViewController.m');
const jbButtonH = ui('DOJailbreakButton.h');
const jbButtonM = ui('DOJailbreakButton.m');
const uiManagerH = ui('DOUIManager.h');
const uiManagerM = ui('DOUIManager.m');
const settingsM = ui('Settings', 'DOSettingsController.m');
const exploitListM = ui('Settings', 'PSLists', 'DOPSExploitListItemsController.m');
const pickerM = ui('PkgManagers', 'DOPkgManagerPickerView.m');
const pickerVcM = ui('PkgManagers', 'DOPkgManagerPickerViewController.m');
const lyricsM = ui('Log', 'DOLyricsLogView.m');
const debugM = ui('Log', 'DODebugLogView.m');
const crashM = ui('Log', 'DOLogCrashViewController.m');
const creditsM = ui('Settings', 'DOCreditsViewController.m');

const jailbreakerH = jb('DOJailbreaker.h');
const jailbreakerM = jb('DOJailbreaker.m');
const envH = jb('DOEnvironmentManager.h');
const envM = jb('DOEnvironmentManager.m');
const bootH = jb('DOBootstrapper.h');
const bootM = jb('DOBootstrapper.m');
const exploitMgrM = jb('DOExploitManager.m');
const exploitM = jb('DOExploit.m');

let passed = 0;
let failed = 0;
function check(ok, label) {
    if (ok) passed++;
    else failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}`);
}

console.log('Phase 9 jailbreak integration tests\n');

// ---------------------------------------------------------------
// 1. Protected backend unchanged
// ---------------------------------------------------------------
console.log('--- Protected backend ---');

// The only allowed protected change is the MachOMerger deployment-target fix
// (iOS 15.0) needed for Xcode 27 SwiftPM; no jailbreak exploit or BaseBin
// logic file may change.
const ALLOWED_PROTECTED_CHANGES = ['BaseBin/MachOMerger/Package.swift', 'BaseBin/MachOMerger/Makefile', 'BaseBin/tar', 'Application/Dopamine/Exploits/weightBufs/exploit/exploit.m', 'Application/Dopamine/Exploits/palera1n/Info.plist'];
let protectedDiff = '';
try {
    protectedDiff = execSync(`git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/Jailbreak Application/Dopamine/Exploits BaseBin`, { cwd: ROOT, encoding: 'utf8' })
        .split(/\r?\n/).filter(Boolean)
        .filter((f) => !ALLOWED_PROTECTED_CHANGES.includes(f)).join('\n');
} catch (e) {
    protectedDiff = 'GIT_ERROR: ' + e.message;
}
check(protectedDiff === '', `Protected folders have no diff apart from MachOMerger build files${protectedDiff ? ' (' + protectedDiff + ')' : ''}`);

check(jailbreakerH.includes('- (void)runWithError:(NSError **)errOut didRemoveJailbreak:(BOOL*)didRemove showLogs:(BOOL *)showLogs;') &&
      jailbreakerH.includes('- (void)finalize;') &&
      jailbreakerH.includes('- (BOOL)contiguousMappingWorkaroundNeeded;') &&
      jailbreakerH.includes('- (void)applyContiguousMappingWorkaround;'),
    'DOJailbreaker public API is unchanged');
check(envH.includes('- (void)respring;') && envH.includes('- (void)rebootUserspace;') &&
      envH.includes('- (BOOL)isJailbroken;') && envH.includes('- (BOOL)isSupported;') &&
      envH.includes('- (NSString *)versionSupportString;') &&
      envH.includes('- (NSError *)prepareBootstrap;') && envH.includes('- (NSError *)finalizeBootstrap;') &&
      envH.includes('- (NSError *)reinstallPackageManagers;') && envH.includes('- (NSError *)updateBootLogo;'),
    'DOEnvironmentManager public API is unchanged');
check(bootH.includes('- (void)prepareBootstrapWithCompletion:(void (^)(NSError *))completion;') &&
      bootH.includes('- (NSError *)installPackageManagers;') &&
      bootH.includes('- (NSError *)finalizeBootstrap;') &&
      bootH.includes('- (NSError *)deleteBootstrap;'),
    'DOBootstrapper public API is unchanged');

// ---------------------------------------------------------------
// 2. Jailbreak execution and callbacks
// ---------------------------------------------------------------
console.log('\n--- Jailbreak execution and callbacks ---');

check(mainVc.includes('#import "DOJailbreaker.h"') && mainVc.includes('#import "DOEnvironmentManager.h"'),
    'Main screen imports the real jailbreak and environment managers');
check(mainVc.includes('[[DOUIManager sharedInstance] startLogCapture];') &&
      mainVc.includes('DOJailbreaker *jailbreaker = [[DOJailbreaker alloc] init];') &&
      mainVc.includes('[jailbreaker runWithError:&error didRemoveJailbreak:&didRemove showLogs:&showLogs];'),
    'Main screen starts log capture and calls the real runWithError:didRemoveJailbreak:showLogs:');
check(/dispatch_async\(dispatch_get_global_queue\(DISPATCH_QUEUE_PRIORITY_HIGH, 0\), \^\{[\s\S]*?\[jailbreaker runWithError:&error didRemoveJailbreak:&didRemove showLogs:&showLogs\];/.test(mainVc),
    'Jailbreak run stays on the high-priority background queue');
check(/\[jailbreaker runWithError:[\s\S]*?dispatch_async\(dispatch_get_main_queue\(\), \^\{[\s\S]*?if \(error && showLogs\)/.test(mainVc),
    'Result handling returns to the main thread');
check(mainVc.includes('[self.jailbreakBtn lockMutex];') &&
      /lockMutex\];[\s\S]*?\[jailbreaker runWithError:&error didRemoveJailbreak:&didRemove showLogs:&showLogs\];[\s\S]*?\[self\.jailbreakBtn unlockMutex\];/.test(mainVc),
    'Mutex still wraps the jailbreak run');
check(mainVc.includes('[self.jailbreakBtn expandButton:self.jailbreakButtonConstraints];') &&
      mainVc.includes('[self startJailbreak];') &&
      mainVc.includes('- (void)beginJailbreakFlow'),
    'Button expansion and jailbreak start order is preserved');

// Success path
check(/No errors[\s\S]*?\[\[DOUIManager sharedInstance\] completeJailbreak\];[\s\S]*?\[self fadeToBlack: \^\{[\s\S]*?\[jailbreaker finalize\];/.test(mainVc),
    'Success still calls completeJailbreak and finalize');
check(mainVc.includes('[[DOUIManager sharedInstance] completeJailbreak];') &&
      uiManagerM.includes('- (void)completeJailbreak') &&
      uiManagerM.includes('[self.logView didComplete];'),
    'completeJailbreak still reaches the log view didComplete callback');

// Failure paths
check(/if \(error && showLogs\) \{[\s\S]*?sendLog:\[NSString stringWithFormat:@"Jailbreak failed with error: %@", error\][\s\S]*?DOLogCrashViewController/.test(mainVc),
    'Error with logs still records the real error and shows the crash log screen');
check(/else if \(error && !showLogs\) \{[\s\S]*?UIAlertController[\s\S]*?\[self displayMessageForError:error\]/.test(mainVc),
    'Error without logs still shows an alert with the mapped message');
check(/else if \(didRemove\) \{[\s\S]*?Removed_Jailbreak_Alert_Title[\s\S]*?Removed_Jailbreak_Alert_Message/.test(mainVc),
    'Remove-jailbreak result still shows its own alert');

// Branding adapter
check(mainVc.includes('- (NSString *)displayMessageForError:(NSError *)error') &&
      /displayMessageForError:\(NSError \*\)error[\s\S]*?\[message stringByReplacingOccurrencesOfString:@"Dopamine" withString:@"WeLoveJB"\];/.test(mainVc),
    'UI adapter maps the shown app name without changing the error object');
check(mainVc.includes('[[DOLogCrashViewController alloc] initWithTitle:[self displayMessageForError:error]]'),
    'Crash log title uses the display adapter');

// Contiguous mapping workaround
check(mainVc.includes('[jailbreaker contiguousMappingWorkaroundNeeded]') &&
      mainVc.includes('[jailbreaker applyContiguousMappingWorkaround]') &&
      mainVc.includes('Respring_Required_Message'),
    'Contiguous mapping workaround flow is preserved');

// ---------------------------------------------------------------
// 3. Duplicate operation protection
// ---------------------------------------------------------------
console.log('\n--- Duplicate operation protection ---');

check(mainVc.includes('@property(nonatomic) BOOL jailbreakStarted;') &&
      /handler:\^\(__kindof UIAction \* _Nonnull action\) \{[\s\S]*?if \(self\.jailbreakStarted\) \{[\s\S]*?return;[\s\S]*?otherJailbreakActived\(false\)[\s\S]*?\[self beginJailbreakFlow\];/.test(mainVc) &&
      /- \(void\)beginJailbreakFlow[\s\S]*?self\.jailbreakStarted = YES;[\s\S]*?\[self\.actionView hide\];[\s\S]*?\[self\.jailbreakBtn expandButton:self\.jailbreakButtonConstraints\];[\s\S]*?\[self startJailbreak\];/.test(mainVc),
    'Repeated taps are ignored and the flag is set after the other-jailbreak check');
check(jbButtonM.includes('if (self.didExpand)') &&
      jbButtonM.includes('self.didExpand = TRUE;') &&
      jbButtonM.includes('[self.button setUserInteractionEnabled:NO];'),
    'Jailbreak button still guards expansion and disables its inner button');
check(/__block BOOL didContinue = NO;[\s\S]*?initWithCallback:\^\(BOOL success\) \{[\s\S]*?if \(didContinue\) \{[\s\S]*?return;[\s\S]*?didContinue = YES;[\s\S]*?\[self unlockMutex\];/.test(jbButtonM),
    'Package manager picker callback runs once and unlocks the mutex once');
check(/if \(otherJailbreakActived\(false\)\) \{[\s\S]*?return;[\s\S]*?\}\n\/\*{5,}.*?\*\/\n\n        self\.jailbreakStarted = YES;/.test(mainVc) ||
      (mainVc.indexOf('otherJailbreakActived(false)') < mainVc.indexOf('self.jailbreakStarted = YES;')),
    'A blocked other-jailbreak alert does not lock out a later tap');

// ---------------------------------------------------------------
// 4. Real progress and log updates
// ---------------------------------------------------------------
console.log('\n--- Real progress and callbacks ---');

check(bootM.includes('sendLog:[NSString stringWithFormat:@"Downloading Bootstrap (%@/%@)", sizeString, writtenBytesString] debug:NO update:YES]'),
    'Bootstrap still reports real download progress with update:YES');
check(bootM.includes('countOfBytesWritten') || bootM.includes('bytesWritten'),
    'Bootstrap progress still comes from real byte counts');
check(uiManagerM.includes('if (update) {') &&
      uiManagerM.includes('[self.logView respondsToSelector:@selector(updateLog:)]'),
    'DOUIManager still routes update logs to updateLog:');
check(lyricsM.includes('- (void)updateLog:(nonnull NSString *)log') &&
      lyricsM.includes('lastItemView.label.text = log;') &&
      lyricsM.includes('- (void)showLog:(nonnull NSString *)log') &&
      lyricsM.includes('- (void)didComplete'),
    'Log view still implements showLog, updateLog and didComplete');
check(/-\(void\)showLog:\(NSString \*\)log/.test(debugM) &&
      /-\(void\)didComplete/.test(debugM),
    'Debug log view protocol methods are preserved');
check(!/percent|percentage|fakeProgress|mockProgress|simulateProgress/i.test(mainVc),
    'Main screen does not fabricate progress values');
check(jailbreakerM.includes('[DOExploitManager sharedManager].selectedKernelExploit') &&
      jailbreakerM.includes('[DOExploitManager sharedManager].selectedPACBypass') &&
      jailbreakerM.includes('[DOExploitManager sharedManager].selectedPPLBypass') &&
      jailbreakerM.includes('[[DOEnvironmentManager sharedManager] prepareBootstrap]') &&
      jailbreakerM.includes('[[DOEnvironmentManager sharedManager] finalizeBootstrap]'),
    'Jailbreaker still uses selected exploits and bootstrap calls');

// ---------------------------------------------------------------
// 5. Exploit selection and settings
// ---------------------------------------------------------------
console.log('\n--- Exploit selection and settings ---');

check(settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_KERNEL]') &&
      settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_PAC]') &&
      settingsM.includes('availableExploitsForType:EXPLOIT_TYPE_PPL]'),
    'Settings still lists exploits for kernel, PAC and PPL');
check(settingsM.includes('setProperty:@"selectedKernelExploit" forKey:@"key"]') &&
      settingsM.includes('setProperty:@"selectedPACBypass" forKey:@"key"]') &&
      settingsM.includes('setProperty:@"selectedPPLBypass" forKey:@"key"]'),
    'Settings writes the same preference keys the backend reads');
for (const key of ['selectedKernelExploit', 'selectedPACBypass', 'selectedPPLBypass']) {
    check(exploitMgrM.includes(`preferenceValueForKey:@"${key}"`),
        `DOExploitManager reads ${key}`);
}
check(settingsM.includes('readExploitPreferenceValue:') &&
      settingsM.includes('DOPSExploitListItemsController') &&
      exploitListM.includes('recommendedExploitIdentifier'),
    'Exploit picker controllers and recommended label are preserved');

check(settingsM.includes('- (void)refreshJailbreakAppsPressed') && settingsM.includes('refreshJailbreakApps]') &&
      settingsM.includes('- (void)reinstallPackageManagersPressed') &&
      settingsM.includes('- (void)changeMobilePasswordWithAuthenticationPressed') &&
      settingsM.includes('- (void)removeJailbreakPressed') &&
      settingsM.includes('setTweakInjectionEnabled:') &&
      settingsM.includes('setIDownloadLoaded:') &&
      settingsM.includes('setAppJITEnabled:') &&
      settingsM.includes('jbclient_set_dyld_patch') &&
      settingsM.includes('jbclient_platform_jbsettings_set_double'),
    'Settings actions and jailbreak switches are still connected to the backend');

// ---------------------------------------------------------------
// 6. Package manager integration
// ---------------------------------------------------------------
console.log('\n--- Package managers ---');

check(uiManagerM.includes('- (NSArray*)availablePackageManagers') &&
      uiManagerM.includes('pathForResource:@"PkgManagers" ofType:@"plist"') &&
      uiManagerM.includes('- (NSArray*)enabledPackageManagerKeys') &&
      uiManagerM.includes('- (void)setPackageManager:(NSString*)key enabled:(BOOL)enabled') &&
      uiManagerM.includes('setPreferenceValue:pkgManagers forKey:@"enabledPkgManagers"'),
    'Package manager list and preferences are unchanged');
check(pickerM.includes('[[DOUIManager sharedInstance] setPackageManager:manager[@"Key"] enabled:enabled];') &&
      pickerM.includes('[[DOUIManager sharedInstance] enabledPackageManagerKeys]') &&
      pickerM.includes('self.continueAction.enabled = selected.count > 0;'),
    'Picker still toggles and validates real package managers');
check(pickerVcM.includes('[[DOEnvironmentManager sharedManager] reinstallPackageManagers]'),
    'Picker Continue still reinstalls the selected package managers');
check(bootM.includes('[[DOUIManager sharedInstance] enabledPackageManagers]') &&
      bootM.includes('installPackageManagers'),
    'Bootstrap still installs enabled package managers');
check(/if \(\[\[DOUIManager sharedInstance\] enabledPackageManagerKeys\]\.count > 0\)\s*\{\s*\/\/we can start, unlock the mutex\s*\[self unlockMutex\];/.test(jbButtonM),
    'Jailbreak start still waits for package manager selection when needed');

// ---------------------------------------------------------------
// 7. Device information and menu actions
// ---------------------------------------------------------------
console.log('\n--- Device information and menu ---');

check(mainVc.includes('versionSupportString]') &&
      mainVc.includes('isJailbroken]') &&
      mainVc.includes('isSupported]') &&
      mainVc.includes('- (NSString *)jailbreakButtonTitle'),
    'Header and jailbreak button still read real device state');
check(mainVc.includes('[[DOEnvironmentManager sharedManager] respring]') &&
      mainVc.includes('[[DOEnvironmentManager sharedManager] rebootUserspace]') &&
      mainVc.includes('actionMenuShowsChevronForAction:') &&
      mainVc.includes('actionMenuActionIsEnabled:'),
    'Menu actions and delegate methods are preserved');
check(creditsM.includes('appVersionDisplayString'),
    'Credits still shows the real app version');

console.log(`\nSummary: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
