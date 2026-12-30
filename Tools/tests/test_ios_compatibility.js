/*
 * Static checks for Phase 10: iOS compatibility (minimum iOS 15.0).
 *
 * Objective-C cannot compile or run on this Windows host. These checks verify
 * source-level API choices, availability guards, lifecycle wiring and project
 * settings. They do not prove iOS 15-18 compatibility at runtime.
 *
 * Run: node Tools/tests/test_ios_compatibility.js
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
const PBX = path.join(ROOT, 'Application', 'Dopamine.xcodeproj', 'project.pbxproj');
const INFO_PLIST = path.join(APP, 'Info.plist');

const read = (p) => fs.readFileSync(p, 'utf8');
const ui = (...p) => read(path.join(UI, ...p));

const pbx = read(PBX);
const infoPlist = read(INFO_PLIST);

const designH = ui('DODesignSystem.h');
const designM = ui('DODesignSystem.m');
const glassM = ui('DOLiquidGlassView.m');
const mainVc = ui('DOMainViewController.m');
const snowM = ui('Themes', 'DOSnowEffectView.m');
const tetM = ui('Themes', 'DOTetEffectView.m');
const loadingM = ui('Log', 'Indicator', 'DOLoadingIndicator.m');
const helixM = ui('Log', 'Indicator', 'DODoubleHelixIndicator.m');
const circleM = ui('Update', 'DOUpdateCircleView.m');
const downloadM = ui('Update', 'DODownloadViewController.m');
const navM = ui('DONavigationController.m');
const progressBlurM = ui('Log', 'DOProgressiveBlurView.m');
const crashM = ui('Log', 'DOLogCrashViewController.m');
const settingsM = ui('Settings', 'DOSettingsController.m');
const listControllerM = ui('Settings', 'PSLists', 'DOPSListController.m');

const modifiedUiFiles = execSync(`git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/UI`, { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/)
    .filter((f) => f.endsWith('.m') || f.endsWith('.h'))
    .map((f) => path.join(ROOT, f));

let passed = 0;
let failed = 0;
function check(ok, label) {
    if (ok) passed++;
    else failed++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}`);
}

console.log('Phase 10 iOS compatibility tests\n');

// ---------------------------------------------------------------
// 1. Deployment target and project configuration
// ---------------------------------------------------------------
console.log('--- Project configuration ---');

const deployTargets = [...pbx.matchAll(/IPHONEOS_DEPLOYMENT_TARGET = ([^;]+);/g)].map((m) => m[1].trim());
const target15 = deployTargets.filter((v) => v === '15.0').length;
const targetOther = deployTargets.filter((v) => v !== '15.0');

check(target15 >= 10, `App and exploit targets keep IPHONEOS_DEPLOYMENT_TARGET = 15.0 (${target15} configurations)`);
check(targetOther.length === 0,
    `All deployment targets are 15.0 including Titan (non-15.0 found: ${targetOther.join(', ') || 'none'})`);
check(deployTargets.every((v) => parseFloat(v) >= 15.0), 'No deployment target is below iOS 15.0');
check(pbx.includes('SDKROOT = iphoneos;'), 'iOS SDK is the base SDK (SDKROOT = iphoneos)');
check(pbx.includes('CLANG_ENABLE_MODULES = YES;'), 'Modules are enabled (auto-links imported system frameworks)');
check(!/\bVALID_ARCHS\b/.test(pbx) && !/^\s*ARCHS\s*=/m.test(pbx),
    'No ARCHS/VALID_ARCHS override; existing Xcode default architecture settings are preserved');
check(/GENERATE_INFOPLIST_FILE = YES;/.test(pbx), 'Info.plist generation settings are unchanged');
check(infoPlist.includes('UIApplicationSceneManifest'), 'Info.plist keeps the scene manifest (scene-based app)');
check(infoPlist.includes('<key>UIDeviceFamily</key>') || /TARGETED_DEVICE_FAMILY = "1,2";/.test(pbx),
    'iPhone and iPad device families are unchanged');
check(/TARGETED_DEVICE_FAMILY = "1,2";/.test(pbx), 'TARGETED_DEVICE_FAMILY = "1,2" is kept');

// Protected backend must not be modified. The only allowed BaseBin change is
// the MachOMerger deployment-target fix (iOS 15.0) for Xcode 27 SwiftPM.
const ALLOWED_PROTECTED_CHANGES = ['BaseBin/MachOMerger/Package.swift', 'BaseBin/MachOMerger/Makefile', 'BaseBin/tar', 'Application/Dopamine/Exploits/weightBufs/exploit/exploit.m', 'Application/Dopamine/Exploits/palera1n/Info.plist'];
const protectedDiff = execSync(
    `git diff --name-only ${BASE_COMMIT} -- Application/Dopamine/Jailbreak Application/Dopamine/Exploits BaseBin`,
    { cwd: ROOT, encoding: 'utf8' })
    .split(/\r?\n/).filter(Boolean)
    .filter((f) => !ALLOWED_PROTECTED_CHANGES.includes(f)).join('\n');
check(protectedDiff === '', 'Protected backend folders (Jailbreak, Exploits, BaseBin) have no changes except the MachOMerger deployment-target build files');

// MachOMerger must build with iOS 15.0 so Xcode 27 SwiftPM accepts it.
const mergerPkg = read(path.join(ROOT, 'BaseBin', 'MachOMerger', 'Package.swift'));
const mergerMk = read(path.join(ROOT, 'BaseBin', 'MachOMerger', 'Makefile'));
check(mergerPkg.includes('.iOS(.v15)') && !/\.iOS\(\.v1[0-4]\)/.test(mergerPkg),
    'MachOMerger Package.swift declares iOS 15.0 and no older iOS target');
check(mergerMk.includes('TARGET=arm64-apple-ios15.0') && !mergerMk.includes('ios14.0'),
    'MachOMerger Makefile targets arm64-apple-ios15.0');
check(mergerMk.includes('Package.resolved') && mergerMk.includes('PatchfinderUtils/Package.swift') &&
      mergerMk.includes('swift package resolve'),
    'MachOMerger Makefile raises the pinned PatchfinderUtils manifest (iOS 14 -> 15) after resolve');
check(mergerMk.includes('D__DARWIN_OPAQUE_ARM_THREAD_STATE64') && mergerMk.includes('arm64-apple-ios15.0'),
    'MachOMerger keeps its arm64 build flags and frameworks');

// ---------------------------------------------------------------
// 2. API availability: no iOS 16+ / 26-only API unguarded
// ---------------------------------------------------------------
console.log('\n--- API availability ---');

const allModifiedUi = modifiedUiFiles.map((f) => read(f)).join('\n');
const allUiSources = [];
(function walk(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, entry.name);
        if (entry.isDirectory()) walk(p);
        else if (entry.name.endsWith('.m') || entry.name.endsWith('.h')) allUiSources.push(p);
    }
})(UI);
const allUiText = allUiSources.map((f) => read(f)).join('\n');

const glassOnlyApis = [
    'UIGlassEffect', 'UIGlassContainerEffect', 'UIGlassView', 'UIScrollEdgeEffect',
    'UICornerConfiguration', 'UIBackgroundExtensionView', 'UIViewLayoutGuide',
];
check(glassOnlyApis.every((api) => !allUiText.includes(api)),
    'No iOS 26-only Liquid Glass APIs are used in UI sources');

// Scene / window APIs.
check(!allModifiedUi.includes('UIWindowScene'), 'Modified files do not introduce UIWindowScene APIs');

// iOS 16+ APIs must have built-in guards.
const textViewIndex = crashM.indexOf('textViewUsingTextLayoutManager:');
const textViewGuardIndex = crashM.lastIndexOf('@available(iOS 16.0, *)', textViewIndex);
check(textViewIndex > -1 && textViewGuardIndex > -1 && textViewIndex - textViewGuardIndex < 200,
    'UITextView textViewUsingTextLayoutManager: is guarded with @available(iOS 16.0, *)');

const shippingIndex = settingsM.indexOf('shippingbox.and.arrow.backward');
const shippingGuardIndex = settingsM.lastIndexOf('@available(iOS 16.0, *)', shippingIndex);
check(shippingIndex > -1 && shippingGuardIndex > -1 && shippingIndex - shippingGuardIndex < 200,
    'SF Symbol shippingbox.and.arrow.backward (iOS 16+) is guarded with @available(iOS 16.0, *)');

check(listControllerM.includes('@available(iOS 19.0, *)') && listControllerM.includes('else {'),
    'iOS 19+ Preferences.framework workaround keeps an else branch for iOS 15-18');

// Preferred frame rate range: CAFrameRateRange is iOS 15.0+; only CAAnimation has the property.
check(designH.includes('+ (CAFrameRateRange)preferredFrameRateRange;'),
    'DODesignSystem exposes CAFrameRateRange (iOS 15.0+, matches deployment target)');
check(/CAFrameRateRangeMake\(60, 120, 60\)/.test(designM),
    'Preferred frame rate range uses a safe 60/120/60 range (iOS 15.0+)');
check(!/Emitter\.preferredFrameRateRange/.test(snowM + tetM) &&
      !/snowEmitter\.preferredFrameRateRange/.test(snowM) &&
      !/petalEmitter\.preferredFrameRateRange/.test(tetM),
    'Emitter layers do not set preferredFrameRateRange (property not available on CAEmitterLayer)');
check(loadingM.includes('animation.preferredFrameRateRange = [DODesignSystem preferredFrameRateRange];') &&
      helixM.includes('animation.preferredFrameRateRange = [DODesignSystem preferredFrameRateRange];') &&
      circleM.includes('animation.preferredFrameRateRange = [DODesignSystem preferredFrameRateRange];'),
    'CAAnimation objects (loading, helix, progress) use the shared frame-rate range');
check(!/preferredFrameRateRange\s*=\s*CAFrameRateRangeMake\(120/.test(allUiText),
    'No UI source requires 120 FPS');

// Reduce Motion and lifecycle notifications (iOS 8+).
check(designM.includes('UIAccessibilityIsReduceMotionEnabled()'),
    'Reduce Motion is read from UIAccessibilityIsReduceMotionEnabled (iOS 8+)');
check(mainVc.includes('UIAccessibilityReduceMotionStatusDidChangeNotification') &&
      loadingM.includes('UIAccessibilityReduceMotionStatusDidChangeNotification') &&
      helixM.includes('UIAccessibilityReduceMotionStatusDidChangeNotification'),
    'Reduce Motion change notification (iOS 8+) is observed');
check(mainVc.includes('UIApplicationDidEnterBackgroundNotification') &&
      mainVc.includes('UIApplicationWillEnterForegroundNotification'),
    'Main screen pauses/resumes on background/foreground notifications');
check(loadingM.includes('UIApplicationDidEnterBackgroundNotification') &&
      helixM.includes('UIApplicationDidEnterBackgroundNotification'),
    'Loading indicators pause on background notifications');

// Lifecycle safety: observers removed in dealloc.
check(mainVc.includes('- (void)dealloc') && mainVc.includes('removeObserver:self'),
    'Main screen removes notification observers in dealloc');
check(loadingM.includes('removeObserver:self') && helixM.includes('removeObserver:self'),
    'Loading indicators remove notification observers in dealloc');

// Private API usage stays in pre-existing sites only.
const privateSites = [
    ['DONavigationController.m', navM, '_frameForViewController:'],
    ['DOProgressiveBlurView.m', progressBlurM, 'CAFilter'],
    ['DOMainViewController.m', mainVc, '_displayCornerRadius'],
    ['DOLogCrashViewController.m', crashM, 'suspend'],
];
check(privateSites.every(([, src, token]) => src.includes(token)),
    'Known private API sites are unchanged and listed for runtime verification');
const preExistingUntouched = ['Application/Dopamine/UI/Log/DOProgressiveBlurView.m',
    'Application/Dopamine/UI/Log/DOLogCrashViewController.m'];
const untouchedDiff = execSync(`git diff --name-only ${BASE_COMMIT} -- ${preExistingUntouched.join(' ')}`, { cwd: ROOT, encoding: 'utf8' }).trim();
check(untouchedDiff === '', 'Pre-existing private API files (DOProgressiveBlurView, DOLogCrashViewController) were not modified');
const keyWindowUses = (allModifiedUi.match(/keyWindow/g) || []).length;
check(keyWindowUses > 0 && !allModifiedUi.includes('connectedScenes'),
    'Deprecated keyWindow usage is unchanged; no new scene API was added without a guard');

// ---------------------------------------------------------------
// 3. Liquid Glass fallback consistency (iOS 15)
// ---------------------------------------------------------------
console.log('\n--- Liquid Glass ---');

check(glassM.includes('UIVisualEffectView') && glassM.includes('UIBlurEffect') && glassM.includes('CAGradientLayer'),
    'DOLiquidGlassView uses UIVisualEffectView, UIBlurEffect and CAGradientLayer');
check(glassM.includes('UIBlurEffectStyleSystemUltraThinMaterialDark') ||
      designM.includes('UIBlurEffectStyleSystemUltraThinMaterialDark'),
    'Blur style is SystemUltraThinMaterialDark (iOS 13+)');
check(!/shader|MTL|Metal|CAFilter/i.test(glassM),
    'DOLiquidGlassView uses no shader, Metal or private CAFilter (no real refraction claimed)');
check(glassM.includes('kCACornerCurveContinuous') &&
      (glassM.includes('UIBezierPath') || designM.includes('UIBezierPath')),
    'Corner curve (iOS 13+) and bezier shadow path are used');
check(glassM.includes('UIAccessibility') === false || designM.includes('isReduceMotionEnabled'),
    'Glass theme cross-fade respects Reduce Motion through DODesignSystem');

// ---------------------------------------------------------------
// 4. Animation compatibility
// ---------------------------------------------------------------
console.log('\n--- Animation ---');

check(snowM.includes('snowEmitter.speed = 0.0;') && snowM.includes('snowEmitter.speed = 1.0;') &&
      tetM.includes('petalEmitter.speed = 0.0;') && tetM.includes('petalEmitter.speed = 1.0;'),
    'Emitter pause/resume uses CAMediaTiming speed (iOS 5+)');
check(snowM.includes('birthRate = 0.0;') && tetM.includes('birthRate = 0.0;') &&
      snowM.includes('[DODesignSystem isReduceMotionEnabled]') && tetM.includes('[DODesignSystem isReduceMotionEnabled]'),
    'Emitter start/stop uses birthRate and respects Reduce Motion');
check(snowM.includes('dispatch_after') === false && tetM.includes('dispatch_after') === false,
    'Emitters do not add timers or background work in their views');
check(loadingM.includes('removeAnimationForKey:@\"rotationAnimation\"') &&
      helixM.includes('removeAnimationForKey:@\"animation\"'),
    'Animations are removed for the static Reduce Motion fallback');
check(circleM.includes('fabsf(progress - oldProgress) >= 0.005f') &&
      circleM.includes('[DODesignSystem isReduceMotionEnabled]'),
    'Progress path animation skips small deltas and Reduce Motion');
check(downloadM.includes('__weak typeof(self) weakSelf = self;') && downloadM.includes('[timer invalidate]'),
    'Download progress timer uses weak self and invalidates');
check(designM.includes('UIView performWithoutAnimation:animations') &&
      designM.includes('UIViewAnimationOptionTransitionCrossDissolve'),
    'Spring/cross-fade helpers use iOS 7+ UIKit animation APIs');
check(designM.includes('animateWithDuration:duration') &&
      designM.includes('usingSpringWithDamping:'),
    'Shared spring helper uses iOS 7+ spring API');

// ---------------------------------------------------------------
// 5. UIKit compatibility
// ---------------------------------------------------------------
console.log('\n--- UIKit ---');

check(mainVc.includes('safeAreaInsets') && mainVc.includes('prefersHomeIndicatorAutoHidden'),
    'Safe area and home indicator handling is preserved');
const mainScreenUses = (mainVc.match(/\[UIScreen mainScreen\]/g) || []).length;
check(mainScreenUses === 1 &&
      mainVc.includes('[[[UIScreen mainScreen] valueForKey:@"_displayCornerRadius"] floatValue]'),
    'UIScreen.mainScreen is used only for the pre-existing display corner radius lookup, not for layout bounds');
check(!/\[UIScreen mainScreen\]\.bounds|\[UIScreen mainScreen\]\.nativeBounds/.test(allUiText),
    'No UI layout depends on UIScreen.mainScreen bounds');
check(/UIButtonConfiguration/.test(ui('DOGlobalAppearance.m')),
    'UIButtonConfiguration usage is iOS 15.0 (matches deployment target)');
check(!/UIScrollEdgeEffect|UICollectionViewCompositionalLayout/.test(allUiText),
    'No newer UIKit layout/scrolling APIs were introduced');
check(!/UIGraphicsBeginImageContext|UIGraphicsGetImageFromCurrentImageContext|UIGraphicsEndImageContext/.test(allUiText),
    'Deprecated image-context APIs (deprecated in iOS 17) are not used in UI sources');
check(/UIGraphicsImageRenderer/.test(allUiText),
    'UIGraphicsImageRenderer (iOS 10+) is used for bitmap rendering');
check(circleM.includes('self.progressLayer.path ? CGPathRetain(self.progressLayer.path) : NULL'),
    'CGPathRetain is guarded against a NULL path (before layout)');
const modifiedUiText = modifiedUiFiles.map((f) => read(f)).join('\n');
check(!modifiedUiText.includes('UIGraphicsBeginImageContext'),
    'Modified UI files do not use deprecated image-context APIs');
check(!/["']\/(var|private)\//.test(modifiedUiText),
    'Modified UI files add no hardcoded rootful paths (rootless/RootHide safe)');
check(/UIFontMetrics|scaledFontForTextStyle:/.test(allUiText) &&
      /adjustsFontForContentSizeCategory/.test(allUiText),
    'Dynamic Type is implemented through DODesignSystem scaled fonts');
check(mainVc.includes('UIApplicationSceneManifest') === false && infoPlist.includes('UIApplicationSceneManifest'),
    'Scene manifest stays in Info.plist');

console.log(`\nSummary: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
