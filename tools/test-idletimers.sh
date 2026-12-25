#!/bin/bash
# FEATURE: menu-bar, windows
# test-idletimers.sh: the event-driven timers (common/IdlePulse.h): full pace for a settle time after a change or event, then the idle
# fallback; DMTick (0.25 s -> 1 s on the wall second), libraryWatch (0.2 s -> 1 s), the MacPointer bridge (0.25 s -> 2 s), the Dock's running
# dots (0.75 s -> 2 s) and Aerial 5's pre-commit pass (a change or once a second), with screen-off gates, asynchronous coalesced main-thread
# wakes, orientation/keyboard/engine events, real make-crashmap.py classification, and the lines other Mac tests pin.
#   bash tools/test-idletimers.sh                 the whole test (pure-C rule, live NSTimer/dispatch_source timing, site + crashmap checks, mtf copies)
#   bash tools/test-idletimers.sh --sites <tree>  only the site + crashmap checks on another tree copy (exit 1 with FAIL lines)
cd "$(dirname "$0")" || exit 1
SELF="$PWD/$(basename "$0")"
ROOT=$(cd .. && pwd)
if [ "$1" = "--sites" ] && [ -n "$2" ]; then
  exec python3 -I - "$2" <<'PY'
import os, re, sys
ROOT = sys.argv[1]
def rd(rel):
    p = os.path.join(ROOT, rel)
    try:
        with open(p, errors='replace') as f:
            return f.read()
    except OSError:
        return ''
def fn(src, head):
    i = src.find(head)
    if i < 0: return ''
    b = src.find('{', i)
    if b < 0: return ''
    depth = 0; j = b; n = len(src)
    while j < n:
        c = src[j]
        if c == '/' and j + 1 < n and src[j+1] == '/':
            k = src.find('\n', j); j = n if k < 0 else k; continue
        if c == '/' and j + 1 < n and src[j+1] == '*':
            k = src.find('*/', j + 2); j = n if k < 0 else k + 2; continue
        if c == '"' or c == "'":
            q = c; j += 1
            while j < n:
                if src[j] == '\\': j += 2; continue
                if src[j] == q: j += 1; break
                j += 1
            continue
        if c == '{': depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0: return src[i:j+1]
        j += 1
    return src[i:]
def fn_after(src, marker, head):
    i = src.find(marker)
    return fn(src[i:], head) if i >= 0 else ''
def lines_of(body):
    return [l.rstrip() for l in body.split('\n')]

core = rd('statusbar/MSBDCoreInit.x'); wmin = rd('statusbar/MSBDWindowMinimize.x')
wcore = rd('statusbar/MSBDWindowCore.x'); fq = rd('statusbar/MSBDForceQuit.x')
cc = rd('statusbar/MSBDControlCenterToday.x'); bar = rd('statusbar/MSBDBarLayout.x')
look = rd('statusbar/MSBDBarLook.x'); leg = rd('statusbar/MSBDLegacyEngines.x')
inp = rd('statusbar/MSBDInputRouter.x'); inph = rd('statusbar/MSBDInputRouter.h')
cih = rd('statusbar/MSBDCoreInternal.h'); ri = rd('dock/RunningIndicator.m')
rdr = rd('dock/RunningDotRule.h'); rules = rd('tools/crashmap-rules.txt')
fails = 0
def check(name, ok):
    global fails
    print(('PASS  ' if ok else 'FAIL  ') + name)
    if not ok: fails += 1

# ---- 1. IdlePulse.h and the cross-TU declarations ----
check('common/IdlePulse.h is included by all five timer sites',
      'IdlePulse.h' in core and 'IdlePulse.h' in wmin and 'IdlePulse.h' in inp and 'IdlePulse.h' in rdr and 'IdlePulse.h' in leg)
check('MSBDCoreInternal.h declares the idle functions as MSBD_INTERNAL, defined non-static in MSBDCoreInit.x',
      'MSBD_INTERNAL void MSBDIdleWakeAll(void);' in cih and 'MSBD_INTERNAL void MSBDIdleTickWake(void);' in cih
      and 'MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature);' in cih
      and 'MSBD_INTERNAL void MSBDIdleWakeAll(void) {' in core and 'MSBD_INTERNAL void MSBDIdleTickWake(void) {' in core
      and 'MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {' in core and 'static void MSBDIdleWatcherStep' not in core
      and not any(re.search(r'extern[^\n]*MSBDIdle', s) for s in (wmin, wcore, fq, cc)))

# ---- 2. DMTick ----
plan = fn(core, 'static void DMTickPlanNext(void) {')
hold = fn(core, 'static BOOL DMIdleHold(void) {')
arm = fn(core, 'static void DMTickArm(double delay) {')
tick = fn(core, 'static void DMTick(void) {')
twake = fn(core, 'static void DMTickWakeAfter(double delay) {')
wakeall = fn(core, 'MSBD_INTERNAL void MSBDIdleWakeAll(void) {')
wnow = fn(core, 'static void DMWatcherWakeNow(void) {')
resume = fn(core, 'static void DMScreenPowerResume(void) {')
sigfn = fn(core, 'static uint64_t DMTickSignature(NSString *realBid, NSString *bid, BOOL ownNow, NSString *bars, BOOL ccActive) {')
body = fn(core, 'static void DMTickBody(void) {')
check('DMTick: next wake from MSBDIdleInterval (0.25 s full, 1 s idle), wall-second aligned via NSDate timeIntervalSince1970, 0.25 s while overlay is open, armed through one generation guard',
      'BOOL hold = DMIdleHold();' in plan and 'double delay = hold ? 0.25 : MSBDIdleInterval(now - gDMTickChangedAt, 0.25, 1.0, MSBD_IDLE_SETTLE);' in plan
      and 'DMProcessAge() < 60.0' in hold and 'gOverlay != nil || gRestoringWindows' in hold
      and 'MSBDIdleAlignedDelay([[NSDate date] timeIntervalSince1970], 1.0, 0.05)' in plan
      and '++gDMTickGen' in arm and 'if (gen != gDMTickGen) return;' in arm
      and 'gDMTickWakeQueued = (delay == 0.0);' in arm and 'DMTick();' in arm
      and 'MSBDDebugIdleQuietUntil()) { DMTickArm(0.25); return; }' in tick)
check('DMTick: wakes hop to main thread first, coalesce in one hop without running inline or re-firing while running',
      'if (![NSThread isMainThread])' in twake and 'if (![NSThread isMainThread])' in wakeall
      and 'if (!rest || gDMTickRunning || gDMTickWakeQueued) return;' in twake and 'DMTickArm(delay);' in twake
      and 'MSBD_INTERNAL void MSBDIdleTickWake(void) { DMTickWakeAfter(0.0); }' in core
      and 'DMTick();' not in twake and 'DMPointerBridgeTick();' not in twake
      and 'DMTickWakeAfter(0.05);' in wakeall and 'MSBDInput_DMPointerBridgeWake();' in wakeall
      and 'DMWatcherWakeNow();' in wakeall
      and 'MSBDIdleTouch(&gDMTickChangedAt, now);' in twake and 0 <= twake.find('MSBDIdleAtRest(now - gDMTickChangedAt') < twake.find('MSBDIdleTouch('))
check('DMTick: screen-on resume restarts full-pace settle + tight tolerance for tick, watcher and pointer bridge, and handles brief off/on before park',
      'MSBDIdleTouch(&gDMTickChangedAt, now);' in resume
      and 'MSBDIdleTouch(&gDMWatcherChangedAt, now);' in resume
      and 'gDMLibraryWatchTimer.tolerance = 0.02;' in resume
      and 'MSBDInput_DMPointerBridgeWake();' in resume
      and 'if (gDMTickParked) { gDMTickParked = NO; DMTick(); }' in resume
      and 'else if (gDMTickStarted && !gDMTickRunning) DMTickArm(0.0);' in resume)
check('DMTick: state signature uses already-read values, explicit gKbLowered != nil, and no unconditional Spotlight/Cover Sheet/Lock Screen walk',
      'MSBDIdleMixDouble(h, gSoftKeyboardH)' in sigfn and 'DMSwitcherVisible()' in sigfn and 'gOverlay != nil' in sigfn
      and 'gKbLowered != nil' in sigfn and 'gDockMenuOpen' in sigfn and 'gHomeMenuOpen' in sigfn and 'DMActiveEngine()' in sigfn
      and 'DMSpotlightShown' not in sigfn and 'DMCoverSheetShown' not in sigfn and 'DMLockUp' not in sigfn
      and 'DMTickSignature(realBid, bid, ownNow, bars, ccActive)' in body
      and 'MSBDIdleObserve(&gDMTickSig, &gDMTickSigHave, sig, &gDMTickChangedAt, CACurrentMediaTime());' in body
      and body.find('if (gDMScreenOff) {') < body.find('DMTickSignature(realBid')
      and 'DMTickPlanNext();' in body
      and 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),\n                   dispatch_get_main_queue(), ^{ DMTick(); });' not in body)
check('DMTick: elapsed-time thresholds with jitter margin (0.85 / 1.85 / 3.70 / 4.85 / 29.95) and lastPrune initialized on first run',
      '>= 0.85' in body and '>= 1.85' in body and '>= 3.70' in body and '>= 4.85' in body and '>= 29.95' in body
      and 'static CFTimeInterval lastPrune = -1.0' in body and 'if (lastPrune < 0.0) lastPrune = nowPrune;' in body)
bl = lines_of(core)
ai = next((i for i, l in enumerate(bl) if 'if (frontChanged) DMLog([NSString stringWithFormat:@"[front] now' in l), -1)
bi = next((i for i, l in enumerate(bl) if l.startswith('    if (frontChanged) {   // (1.8.9.9, 190-F6')), -1)
ci = next((i for i, l in enumerate(bl) if 'int barMenu = DMBarMenuOpen();' in l and i > bi >= 0), -1)
di = next((i for i, l in enumerate(bl) if 'if (MSBDMenuClosesOnFront(' in l and i > ci >= 0), -1)
ei = next((i for i, l in enumerate(bl) if l.startswith('    if (frontChanged || ownChanged) DMTickDockDotsRefresh();')), -1)
check('DMTick: pinned overlay-close block intact (b == a + 2, barMenu + 1, rule + 1); Dock dots refresh follows after it',
      ai >= 0 and bi == ai + 2 and ci == bi + 1 and di == ci + 1 and ei > di)
check('DMTick: pinned tick lines kept (keyboard tick, Home Minimizes Windows, Clean and Respring)',
      any(l.startswith('    DMCSKeyboardTick();') for l in bl)
      and any('if (gHomeMinimizes && DMProcessAge() > 8.0) DMHomeAwayScanKeys();' in l for l in bl)
      and 'DMCheckAerialNote();\n    DMFinderICleanAfterTick();' in core)
prefs = fn(core, 'static void DMPrefsChanged(')
pwr = fn(core, 'static void DMScreenPowerWatch(void) {')
check('DMTick: events wake it (preferences, engine helper, locale, Reduce Motion, keyboard, lock state with NOTIFY_TOKEN_INVALID)',
      'MSBDIdleWakeAll();' in prefs and 'lockstate' in pwr and 'NOTIFY_TOKEN_INVALID' in pwr and 'MSBDIdleWakeAll();' in pwr
      and re.search(r'gDMLocaleGen\+\+;[\s\S]{0,400}?MSBDIdleWakeAll\(\);', core) is not None
      and re.search(r'UIAccessibilityReduceMotionStatusDidChangeNotification[\s\S]{0,300}?MSBDIdleWakeAll\(\);', core) is not None
      and re.search(r'UIKeyboardWillShowNotification[^\n]*MSBDIdleWakeAll\(\);', core) is not None
      and re.search(r'UIKeyboardWillHideNotification[^\n]*MSBDIdleWakeAll\(\);', core) is not None
      and re.search(r'msb\.engines\.changed[\s\S]{0,1200}?MSBDIdleWakeAll\(\);', core) is not None)

# ---- 3. libraryWatch / the watcher ----
ws = fn(core, 'MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {')
wsig = fn(wmin, 'static uint64_t DMSyncWindowsSignature(void) {')
wsync = fn(wmin, 'static void DMSyncWindowsForLibrary(void) {')
check('libraryWatch: 0.2 s timer line pinned; MSBDIdleWatcherStep main-thread guarded, 0.2 s full / 1 s idle / 0.15 s idle tolerance, screen-off guarded; DMWatcherWakeNow resets tolerance to 0.02 s',
      'NSTimer *libraryWatch = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) { DMSyncWindowsForLibrary(); }];' in core
      and 'gDMLibraryWatchTimer = libraryWatch;' in core
      and 'if (![NSThread isMainThread])' in ws
      and 'DMIdleHold() || DMBarRevealWatching() ? 0.2 : MSBDIdleInterval(now - gDMWatcherChangedAt, 0.2, 1.0, MSBD_IDLE_SETTLE)' in ws
      and 'gDMLibraryWatchTimer.tolerance = delay > 0.5 ? 0.15 : 0.02;' in ws
      and 'gDMScreenOff || MSBDCoreIsScreenOff()' in ws
      and ws.find('gDMScreenOff || MSBDCoreIsScreenOff()') < ws.find('gDMLibraryWatchTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:delay];')
      and 'MSBDIdleObserve(&gDMWatcherSig, &gDMWatcherSigHave, signature, &gDMWatcherChangedAt, now);' in ws
      and 'gDMLibraryWatchTimer.tolerance = 0.02;' in wnow
      and wnow.find('gDMLibraryWatchTimer.tolerance = 0.02;') < wnow.find('gDMLibraryWatchTimer.fireDate = [NSDate date];'))
check('libraryWatch: signature computed inside DMSnapBegin/DMSnapEnd and branches by active engine (no wasted cross-engine walks on Stage Manager)',
      all(t in wsig for t in ['DMActiveEngine()', 'DMSMEngine()', 'DMWindowWorkNeeded()', 'DMSwitcherVisible()', 'DMCoverSheetShown()',
                              'DMLibraryVisible()', 'gDockMenuOpen', 'MSBDCoreHomeFolderOpenNow()', 'gSoftKeyboardH', 'DMRealInterfaceOrientation()',
                              '[UIScreen mainScreen].bounds.size', 'if (sm)', 'DMSMFrontWindowKey()', 'else if (eng == DMEngineMilkyWay)',
                              'DMTopWindow()', 'else if (eng == DMEngineAerial || eng == DMEngineZetsu)', 'DMAerialStages()',
                              'DMStageMinimized(st)', '[DMFrontApp() bundleIdentifier]'])
      and wsync.find('DMSnapBegin();') < wsync.find('uint64_t sig = DMSyncWindowsSignature();') < wsync.find('DMSnapEnd();')
      and 'MSBDIdleWatcherStep(sig);' in wsync)

# ---- 4. wake hooks ----
def has(f, head, what='MSBDIdleWakeAll'):
    return what in fn(f, head)
fqb = fn(fq, 'MSBD_WINDOW_CORE_SHARED void DMForceQuitBundle(NSString *bundleID) {')
check('wake hooks: window core (activate, open request when not background, Command-Tab, launch when not suspended, transition, switcher)',
      has(wcore, '- (void)activateApplication:(id)app fromIcon:(id)icon location:(id)location activationSettings:(id)settings actions:(id)actions {')
      and 'if (!background) MSBDIdleWakeAll();' in fn(wcore, '- (void)_handleOpenApplicationRequest:(id)request options:(id)options activationSettings:(id)settings origin:(id)origin withResult:(id)result {')
      and has(wcore, '- (void)viewController:(id)vc selectedApplicationWithDisplayItem:(id)item {')
      and has(wcore, '- (void)launchCurrentSelectedApplication {')
      and has(wcore, '- (void)transactionWillBeginLayoutTransition:(id)transition {')
      and has(wcore, '- (void)viewWillAppear:(BOOL)animated {')
      and (lambda t: 'if (!suspended) MSBDIdleWakeAll();' in t and t.find('if ([identifier isKindOfClass:[NSString class]] && DMSwallowZetsuRelaunch(identifier, engine)) return YES;') < t.find('if (!suspended) MSBDIdleWakeAll();') < t.find('DMSBLaunchOpensWindow(identifier, suspended, engine)'))(fn(wcore, '- (BOOL)launchApplicationWithIdentifier:(id)identifier suspended:(BOOL)suspended {')))
check('wake hooks: Force Quit (after DMGARefuses & DMDockDotsRefresh, app exit, iOS 16 and 18 switcher appearance)',
      'MSBDIdleWakeAll();' in fqb and fqb.find('DMGARefuses(') < fqb.find('DMDockDotsRefresh();') < fqb.find('MSBDIdleWakeAll();')
      and has(fq, '- (void)_didExitWithContext:(id)context {')
      and has(fq, '- (void)viewWillAppearForSwitcherViewController:(id)switcherVC {')
      and has(fq, '- (void)switcherControllerViewWillAppear:(id)switcherVC animated:(BOOL)animated {'))
ccp = cc[cc.find('%group CCPresentSeen'):]
cci = cc[cc.find('%group CCIconLight'):]
check('wake hooks: Control Center present and dismiss, Dock context menu, Cover Sheet leaving and pull, App Library transition',
      'MSBDIdleWakeAll();' in fn(ccp, '- (void)_willPresent {') and 'MSBDIdleWakeAll();' in fn(cci, '- (void)_didDismiss {')
      and 'MSBDIdleWakeAll();' in fn_after(bar, '%hook _UIContextMenuContainerView', '- (void)didMoveToWindow {')
      and 'MSBDIdleWakeAll();' in fn_after(look, '%group CoverSheetLeaving', '- (void)coverSheetSlidingViewController:')
      and 'MSBDIdleWakeAll();' in fn(look, 'static void DMCSPullBegan(id self, SEL _cmd, id vc) {')
      and 'MSBDIdleWakeAll();' in fn(look, 'static void DMCSPullCommit(id self, SEL _cmd, id vc, BOOL presented) {')
      and 'MSBDIdleWakeAll();' in fn(leg, 'static void DMLibVisibleTrans(id self, SEL _cmd, BOOL visible, BOOL transitioning) {')
      and 'MSBDIdleWakeAll();' in fn(leg, 'static void DMLibTrans(id self, SEL _cmd, BOOL transitioning) {'))

# ---- 4b. somebody at the iPad, and the work done every so many seconds (561) ----
act = fn(core, 'MSBD_INTERNAL void MSBDIdleActivity(void) {')
ahd = rd('statusbar/MSBDBarAutoHide.x'); sevent = fn(ahd, 'static void DMBarRevealSendEvent(')
def before(f, a, b):
    i, j = f.find(a), f.find(b); return 0 <= i < j
check('a touch, a wheel or a press keeps the full pace: the -sendEvent: hook reports it, a wake at most twice a second',
      'MSBDIdleActivity();' in sevent and 'if (now - last < 0.5) return;' in act and 'MSBDIdleWakeAll();' in act
      and act.find('if (now - last < 0.5) return;') < act.find('MSBDIdleWakeAll();')
      and 'MSBD_INTERNAL void MSBDIdleActivity(void);' in cih)
ahi = fn(ahd, 'static void DMBarRevealInit(void) {'); seen = fn(core, 'MSBD_INTERNAL void MSBDIdleTouchesSeen(void) {'); may = fn(core, 'MSBD_INTERNAL BOOL MSBDIdleMayRest(void) {')
dpace = fn(core, 'static void DMTickDockDotsPace(void) {'); rpace = fn(ri, '__attribute__((visibility("default"))) void MSBDDockDotsPace(void) {'); xpa = rd('common/CrossPartAPI.h')
check('a timer rests only where a touch is seen: without the -sendEvent: hook (stock status bar, a part left out by the crash guard) the tick, the watcher, the bridge and the dots keep their full pace',
      ahi.find('MSHookMessageEx(sb, @selector(sendEvent:)') >= 0 and ahi.find('MSBDIdleTouchesSeen();') > ahi.find('MSHookMessageEx(sb, @selector(sendEvent:)')
      and 'gDMIdleSees = YES;' in seen and 'return gDMIdleSees && !DMIdleDeskUp() && !DMIdleAssisted();' in may and 'static BOOL gDMIdleSees = NO;' in core and core.count('gDMIdleSees = YES') == 1
      and 'if (!MSBDIdleMayRest()) return YES;' in fn(core, 'static BOOL DMIdleHold(void) {')
      and '!MSBDIdleMayRest() ? MSBDPointerBridgePace(gDMPointerAttached)' in fn(inp, 'static void DMPointerBridgePlan(void) {')
      and '!gRIMayRest ? 0.75' in fn(ri, 'static void RIPlanNext(void) {') and 'static BOOL gRIMayRest = NO;' in ri and ri.count('gRIMayRest = YES') == 1 and 'gRIMayRest = YES;' in rpace)
check('a touch or an event gives the dots their old 0.75 s again too (before: only a new front app or an exit): asked for in every wake, no pass of its own',
      'if (gDMIdleSees) DMTickDockDotsPace();' in wakeall and '"MSBDDockDotsPace"' in dpace and 'tries < 40' in dpace
      and 'gRIChangedAt = CACurrentMediaTime();' in rpace and 'RIPlanNext();' in rpace and 'RIResyncDock' not in rpace
      and '// EXPORT: DockMagnification MSBDDockDotsPace main\nMSBD_EXPORT void MSBDDockDotsPace(void);' in xpa)
bly = rd('statusbar/MSBDBarLayout.x'); lgo = fn(bly, '- (void)traitCollectionDidChange:(UITraitCollection *)previous {')
check('light and dark: the logo label of every menu bar tells the change (no hook in Apple\'s code), and only a change of the style',
      '@interface DMBarLogo : UILabel' in bly and 'logo = [DMBarLogo new];' in bly and '[super traitCollectionDidChange:previous];' in lgo
      and 'previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) MSBDIdleWakeAll();' in lgo and 'if (previous &&' in lgo)
smn = rd('statusbar/MSBDSystemMenus.m'); cct = rd('statusbar/MSBDControlCenterToday.x')
check('gates of whole seconds under the look at rest take the slack off (which app plays: every second, not every other; Today\'s net)',
      'now - lastCheck < every - MSBD_IDLE_SLACK && !gDMAudioCheckNow' in fn(smn, 'static void DMWatchAudioPlaying(void) {')
      and 'if (now - last < 2.0 - MSBD_IDLE_SLACK) return;' in fn(cct, 'static void DMTNTick(void) {'))
mwin = rd('statusbar/MSBDMenuWindow.x')
check('events without a touch: a menu that opens (VoiceOver, a key), a display that comes or goes',
      re.search(r'(?m)^    gOverlay = o;\n    MSBDIdleWakeAll\(\);', mwin) is not None
      and re.search(r'for \(NSString \*n in @\[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification\]\) \[\[NSNotificationCenter defaultCenter\] addObserverForName:n [^\n]*MSBDIdleWakeAll\(\);', core) is not None)
whold = fn(core, 'static BOOL DMIdleHold(void) {'); assisted = fn(core, 'static BOOL DMIdleAssisted(void) {')
check('things without a touch (the reader\'s findings): the pointer at the top edge over a full-screen app, a Home Screen folder the Home button closes, VoiceOver and the other ways to use the iPad without a finger',
      'DMIdleHold() || DMBarRevealWatching() ? 0.2' in fn(core, 'MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {')
      and 'return gBarRevealApp || (gBarRevealCandidate && gDMPointerAttached);' in ahd
      and '|| MSBDCoreHomeFolderOpenNow() ' in whold
      and all(x in assisted for x in ('UIAccessibilityIsVoiceOverRunning()', 'UIAccessibilityIsSwitchControlRunning()', '"_AXSFullKeyboardAccessEnabled"', '"_AXSCommandAndControlEnabled"', 'MSBDIdleEvery(&askedAt')))
check('the App Library closed by the Home button on iPadOS 15, where no hook tells it: the looks keep their pace while it is open, and only there',
      '|| (!gLibraryTransitionHooked && DMLibraryVisible());' in whold and 'gLibraryTransitionHooked = YES;' in fn(leg, 'static void DMLibraryTransitionInstall(void) {'))
swh = leg[leg.index('%hook SBTransitionSwitcherModifierEvent'):]; swh = swh[:swh.index('%end')]
check('Home and a change of app wake the looks by a second way (the App Switcher\'s own event), and so do our own key commands and an app\'s Command-Q',
      swh.count('MSBDIdleWakeAll();') == 1 and all('MSBDIdleWakeAll();' in fn(inp, h) for h in ('static void DMWinKeyCommandFired(id self, SEL _cmd, id sender) {', 'static void DMCSKeyCommandFired(id self, SEL _cmd, id sender) {'))
      and re.search(r'kMSBDQuitFromAppNote, &fromAppTok, dispatch_get_main_queue\(\), \^\(int t\) \{\n        MSBDIdleWakeAll\(\);', inp) is not None)
check('after a rest the three looks come one after the other, the last 0.1 s after the first (all sooner than the 0.125 s of the average before), and the dots are held with them',
      before(wakeall, 'DMWatcherWakeNow();', 'DMTickWakeAfter(0.05);') and 'MSBDInput_DMPointerBridgeWake();' in wakeall
      and 'if (hold && gDMIdleSees) DMTickDockDotsPace();' in plan)
ct1 = fn(wcore, '- (void)viewController:(id)vc selectedApplicationWithDisplayItem:(id)item {')
ct2 = fn(wcore, '- (void)launchCurrentSelectedApplication {')
check('a refused open is no event: the web apps\' refusal comes before the wake in both Command-Tab hooks',
      before(ct1, 'MSBDWebAppEngineBlocksOpen(b)', 'MSBDIdleWakeAll();') and before(ct2, 'MSBDWebAppEngineBlocksOpen(b)', 'MSBDIdleWakeAll();'))
sma = rd('statusbar/MSBDStageManager.x'); dreg = rd('statusbar/MSBDDisplayRegistry.m'); nwf = rd('statusbar/MSBDNativeWindowFinder.m')
clocked = {'DMCheckWelcome': (core, 'static void DMCheckWelcome('), 'DMCheckSMEngineNotice': (sma, 'DMCheckSMEngineNotice(void) {'),
           'DMCheckExtDisplayNotice': (dreg, 'DMCheckExtDisplayNotice(void) {'), 'DMFinderICleanAfterTick': (nwf, 'DMFinderICleanAfterTick(void) {'),
           'DMUpdateFocusCatchers': (leg, 'DMUpdateFocusCatchers(void) {'), 'DMWatchFitToggle': (leg, 'DMWatchFitToggle(void) {'),
           'DMAerial5Watch': (leg, 'static void DMAerial5Watch(void) {')}
bad = [k for k, (src, head) in clocked.items() if 'MSBDIdleEvery(&' not in fn(src, head) or re.search(r'%\s*(2|3|4|5|8|10|20)\b', fn(src, head))]
check('the work done once in so many looks goes by the clock (a counted one takes four times as long at rest)' + (': ' + ', '.join(bad) if bad else ''), not bad)

# ---- 4c. the number itself: standing timer fires a second with the screen on and nothing changing ----
def pace(body, full, args=r'MSBDIdleInterval\([^,]+, ([^,]+(?:\([^)]*\))?), ([^,]+), ([^)]+)\)'):
    m = re.search(args, body)
    if not m: return full
    v = m.group(2).strip()
    d = re.search(r'#define\s+' + re.escape(v) + r'\s+([0-9.]+)', rdr)
    return float(d.group(1)) if d else float(v)
def fires(attached):
    ptr = 0.25 if attached else 1.0
    each = {'tick': pace(plan, 0.25), 'watcher': pace(fn(core, 'MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {'), 0.2),
            'pointer': pace(fn(inp, 'static void DMPointerBridgePlan(void) {'), ptr), 'dots': pace(fn(ri, 'static void RIPlanNext(void) {'), 0.75)}
    n = 0
    for p in each.values():   # (a minute of rest, counted fire by fire)
        t = p
        while t <= 60.0 + 1e-6: n += 1; t += p
    return n / 60.0
quiet, mouse = fires(False), fires(True)
check('at rest at most 3 standing timer fires a second, with and without a trackpad (counted over a minute: %.1f and %.1f)' % (quiet, mouse),
      quiet <= 3.01 and mouse <= 3.01)

# ---- 5. MacPointer bridge ----
pt = fn(inp, 'static void DMPointerBridgePlan(void) {')
pw = fn(inp, 'static void DMPointerBridgeWake(void) {')
ps = fn(inp, 'static void DMPointerBridgeSchedule(void) {')
ptick = fn(inp, 'static void DMPointerBridgeTick(void) {')
pstart = fn(inp, 'static void DMPointerBridgeStart(void) {')
pdev = fn(inp, 'static void DMPointerDeviceApply(uint64_t attached) {')
check('DMPointerBridge: Plan uses MSBDIdleInterval (the pace of 1.9.3 full, 2 s idle), 0.30 s idle tolerance, screen-off guarded; Schedule delegates to Plan without timer recreation churn',
      'MSBDIdleInterval(now - gDMPtrChangedAt, MSBDPointerBridgePace(gDMPointerAttached), 2.0, MSBD_IDLE_SETTLE)' in pt and 'delay > 0.5 ? 0.30 : 0.05' in pt
      and 'if (MSBDCoreIsScreenOff()) return;' in pt and '!gDMPointerTimer || !gDMPointerTimer.valid' in pt
      and 'gDMPointerTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:delay];' in pt
      and 'DMPointerBridgePlan();' in ps and '[gDMPointerTimer invalidate]' not in ps)
check('DMPointerBridge: Wake hops to main thread first, resets tolerance to 0.05 s, coalesces without calling DMPointerBridgeTick inline, screen-off guarded',
      'if (![NSThread isMainThread])' in pw and 'MSBDCoreIsScreenOff()' in pw
      and 'gDMPointerTimer.tolerance = 0.05;' in pw
      and 'if (!rest || gDMPointerTicking || gDMPointerWakeQueued) return;' in pw
      and 'gDMPointerTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:0.1];' in pw and 'DMPointerBridgeTick();' not in pw
      and 'MSBDInput_DMPointerBridgeWake(void) { DMPointerBridgeWake(); }' in inp
      and 'MSBD_INTERNAL void MSBDInput_DMPointerBridgeWake(void);' in inph
      and '#define DMPointerBridgeWake MSBDInput_DMPointerBridgeWake' in inph)
check('DMPointerBridge: prefsChanged gated on !MSBDCoreIsScreenOff(); attach/detach and a changed word touch the clock, the read every 30 s does not; presence & Reduce Motion wake; pinned 2 s lines intact',
      'if (!MSBDCoreIsScreenOff()) { DMPointerBridgeTick(); DMPointerBridgeSchedule(); }' in pstart
      and 'DMPointerAnimTick(); DMPointerBridgeWake();' in pstart
      and pdev.find('MSBDIdleTouch(&gDMPtrChangedAt') >= 0 and pdev.find('MSBDIdleTouch(&gDMPtrChangedAt') < pdev.find('DMPointerBridgeSchedule();')
      and 'MSBDIdleTouch(&gDMPtrChangedAt, lastPrefs);' not in ptick and ptick.count('MSBDIdleTouch(') == 1   # (the settings read every 30 s is no change: 5 s of full pace each time, 3.1 fires a second instead of 3.0)
      and 'if (changed) MSBDIdleTouch(&gDMPtrChangedAt, CACurrentMediaTime());' in ptick
      and 'gDMPointerTicking = NO;' in ptick and ptick.rstrip().endswith('DMPointerBridgePlan();\n}')
      and 'if (CACurrentMediaTime() - lastResizeFollow > 1.9) { lastResizeFollow = CACurrentMediaTime(); DMRZFollow(gDMPtrStyleMac); }' in ptick
      and 'if (CACurrentMediaTime() - lastDeviceCheck > 1.9) { lastDeviceCheck = CACurrentMediaTime(); DMPointerDeviceCheck(); DMPointerAnimTick(); DMMacPointerProcessCheck(); }' in ptick)
dep = pstart.find('UIApplicationDidChangeStatusBarOrientationNotification')
check('DMPointerBridge: both orientation notifications wake everything; the deprecated one is wrapped in -Wdeprecated-declarations pragmas',
      'UIDeviceOrientationDidChangeNotification' in pstart and dep >= 0
      and re.search(r'UIDeviceOrientationDidChangeNotification[\s\S]{0,260}?MSBDIdleWakeAll\(\);', pstart) is not None
      and re.search(r'UIApplicationDidChangeStatusBarOrientationNotification[\s\S]{0,260}?MSBDIdleWakeAll\(\);', pstart) is not None
      and pstart.find('#pragma clang diagnostic push') >= 0
      and pstart.find('#pragma clang diagnostic ignored "-Wdeprecated-declarations"') > pstart.find('#pragma clang diagnostic push')
      and pstart.find('#pragma clang diagnostic ignored "-Wdeprecated-declarations"') < dep
      and pstart.find('#pragma clang diagnostic pop') > dep)

# ---- 6. RIResyncDock ----
rplan = fn(ri, 'static void RIPlanNext(void) {')
robs = fn(ri, 'static void RIObserveAndPlan(NSSet<NSString *> *running, NSArray<UIView *> *icons) {')
rdots = fn(ri, '__attribute__((visibility("default"))) void MSBDDockDotsRefresh(void) {')
rres = fn(ri, 'static void RIResyncDock(void) {')
rpoll = fn(ri, 'void DMStartRunningIndicatorPoll(void) {')
check('RIResyncDock: observes dot signature and plans 0.75 s full, 2 s idle, deduplicated with 200 ms idle leeway and gRIRunningPoll guard',
      'if (!gRITimer || !gRIRunningPoll) return;' in rplan
      and 'MSBDIdleInterval(now - gRIChangedAt, 0.75, kMSBDRunningDotIdleInterval, MSBD_IDLE_SETTLE)' in rplan and '#define kMSBDRunningDotIdleInterval 2.0' in rdr and 'fabs(delay - gRILastDelay) < 0.01' in rplan
      and 'delay > 1.0 ? 200 : 100' in rplan and 'dispatch_source_set_timer(gRITimer,' in rplan
      and 'MSBDIdleObserve(&gRISig, &gRISigHave, sig, &gRIChangedAt, now);' in robs and 'RIPlanNext();' in robs
      and 'dot.hidden' in robs and 'dot.frame' in robs and 'RIWanted()' in robs
      and 'RIObserveAndPlan(running, icons);' in rres and 'NSSet *running = RIWanted() ? RIRunningForStep(YES) : nil;' in rres
      and ri.count('dispatch_source_create') == 1)
check('RIResyncDock: MSBDDockDotsRefresh touches clock on main queue and keeps pinned RIResyncDock guard; poll keeps ctornouikit guard and apply(NO)',
      rdots.find('dispatch_async(dispatch_get_main_queue(), ^{') >= 0
      and rdots.find('dispatch_async(dispatch_get_main_queue(), ^{') < rdots.find('gRIChangedAt = CACurrentMediaTime(); gRILastDelay = 0;')
      and re.search(r'(?m)^        if \(RIWanted\(\)\) RIResyncDock\(\);', rdots) is not None
      and re.search(r'(?m)^        if \(passNow && !blank\) \{ gRIChangedAt = CACurrentMediaTime\(\); gRILastDelay = 0; \}$', rpoll) is not None
      and re.search(r'(?m)^        if \(passNow && !blank\) RIResyncDock\(\);', rpoll) is not None
      and re.search(r'(?m)^    apply\(NO\);$', rpoll) is not None and 'gRITimer' in rpoll)

# ---- 7. Aerial 5's pass before a commit: as in 1.9.4 (a state signature saved next to nothing), but nothing of it with the screen off ----
apass = fn(leg, 'static void DMA5CatchNewStagesPass(void) {'); amasks = fn(leg, 'static void DMA5MasksAtCommit(void) {')
plines = [l.strip() for l in apass.split('\n') if l.strip()]
mlines = [l.strip() for l in amasks.split('\n') if l.strip()]
check('Aerial 5 before a commit: every window looked at before every commit while the screen is on, nothing with the screen off',
      plines[1] == 'DMA5WakeFrameWatcher();' and plines[2].startswith('if (gDMScreenOff) return;')
      and mlines[1] == 'if (!DMA5MacGeometry() || gDMScreenOff || !gA5StageCache.count) return;'
      and 'else DMA5AnswerFitPass(st, now);' in apass and 'MSBDIdle' not in apass and 'due' not in apass and 'MSBDIdle' not in amasks)
check('Aerial 5\'s theme once a second: its gate takes the slack off', 'now - at.doubleValue < 1.0 - MSBD_IDLE_SLACK && [sig' in fn(leg, 'static void DMAerial5ThemeIfChanged(UIView *stage) {'))

# ---- 8. crashmap rules (live make-crashmap.py classifier) and pinned lines ----
rulelines = rules.split('\n')
check('crashmap rules: the pointer bridge by name (its trampolines too) and MSBDIdle + DMTick helpers rule after untouched DMTick rule',
      any(l.startswith('sym MacStatusBarCore ^_*(MSBDInput_)?DMPointerBridge') and l.endswith(' part') for l in rulelines)
      and 'sym MacStatusBarCore ^_*DMTick(Body)?(_block_invoke(_[0-9]+)?(\\.[0-9]+)?)?$ stock' in rulelines
      and any('MSBDIdle(WakeAll|TickWake|WatcherStep|Activity|TouchesSeen|MayRest)|DMIdle(Hold|Assisted|DeskUp)' in l and 'DMTick(Arm|WakeAfter|' in l and l.endswith(' stock') for l in rulelines))
mc_path = os.path.join(ROOT, 'tools/make-crashmap.py')
if os.path.exists(mc_path):
    with open(mc_path, errors='replace') as f:
        mc_src = f.read().rstrip()
    g = {'__name__': 'cm_site'}
    exec(compile(mc_src[:-len('main()')] if mc_src.endswith('main()') else mc_src, mc_path, 'exec'), g)
    _, cm_images, cm_rules, _ = g['load_rules'](os.path.join(ROOT, 'tools/crashmap-rules.txt'))
    cm_hits = [0] * len(cm_rules)
    cm_core = cm_images['MacStatusBarCore']['target']
    cm_dock = cm_images['DockMagnification']['target']
    sec_tick = 'Stage Manager engine notice (tick below)'
    sec_ptr = 'MacPointer bridge'
    got_cm = {
        '_MSBDIdleWakeAll': g['classify']('MacStatusBarCore', '_MSBDIdleWakeAll', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '___MSBDIdleTickWake_block_invoke': g['classify']('MacStatusBarCore', '___MSBDIdleTickWake_block_invoke', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_MSBDIdleWatcherStep': g['classify']('MacStatusBarCore', '_MSBDIdleWatcherStep', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_MSBDIdleActivity': g['classify']('MacStatusBarCore', '_MSBDIdleActivity', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_DMIdleHold': g['classify']('MacStatusBarCore', '_DMIdleHold', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_DMIdleAssisted': g['classify']('MacStatusBarCore', '_DMIdleAssisted', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '___DMTickWakeAfter_block_invoke': g['classify']('MacStatusBarCore', '___DMTickWakeAfter_block_invoke', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '___DMTickArm_block_invoke': g['classify']('MacStatusBarCore', '___DMTickArm_block_invoke', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_DMTickPlanNext': g['classify']('MacStatusBarCore', '_DMTickPlanNext', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_DMTickSignature': g['classify']('MacStatusBarCore', '_DMTickSignature', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_DMWatcherWakeNow': g['classify']('MacStatusBarCore', '_DMWatcherWakeNow', 'MSBDCoreInit.x', sec_tick, cm_rules, cm_core, cm_hits),
        '_MSBDInput_DMPointerBridgeWake': g['classify']('MacStatusBarCore', '_MSBDInput_DMPointerBridgeWake', 'MSBDInputRouter.x', 'the trampolines', cm_rules, cm_core, cm_hits),
        '_DMPointerBridgePlan': g['classify']('MacStatusBarCore', '_DMPointerBridgePlan', 'MSBDInputRouter.x', sec_ptr, cm_rules, cm_core, cm_hits),
        '_RIPlanNext': g['classify']('DockMagnification', '_RIPlanNext', 'RunningIndicator.m', '', cm_rules, cm_dock, cm_hits),
    }
    want_cm = {
        '_MSBDIdleWakeAll': 'stock', '___MSBDIdleTickWake_block_invoke': 'stock', '_MSBDIdleWatcherStep': 'stock',
        '_MSBDIdleActivity': 'stock', '_DMIdleHold': 'stock', '_DMIdleAssisted': 'stock', '___DMTickWakeAfter_block_invoke': 'stock',
        '___DMTickArm_block_invoke': 'stock', '_DMTickPlanNext': 'stock', '_DMTickSignature': 'stock',
        '_DMWatcherWakeNow': 'stock', '_MSBDInput_DMPointerBridgeWake': 'part',
        '_DMPointerBridgePlan': 'part', '_RIPlanNext': 'runningIndicator',
    }
    check('make-crashmap.py classifies every new idle/tick/pointer/dot symbol accurately', got_cm == want_cm)
check('pinned lines kept (startup tick call, 190-F6 block, libraryWatch line, DMA5 observer, RunningIndicator guard)',
      '        DMEnsureLogo(0); DMTick(); });' in core
      and 'if (gDMScreenOff) {' in body
      and 'NSTimer *libraryWatch = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) { DMSyncWindowsForLibrary(); }];' in core
      and 'static void DMA5CatchNewStages(void) {' in leg
      and 'if (passNow && !blank) RIResyncDock();' in rpoll)
sys.exit(1 if fails else 0)
PY
fi

W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-idle.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
say() { if [ "$1" = 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; fails=1; fi; }

echo "== pure C & ObjC-ARC: common/IdlePulse.h under ASan + UBSan"
if clang -std=c11 -O2 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=undefined -I../common -o "$W/tidle" test-idletimers.c 2> "$W/cc.txt"; then
  "$W/tidle"; rc=$?
  say $rc "the idle rule passes every check (interval, wall alignment, hashing, observe/touch, NaN/NULL)"
else
  cat "$W/cc.txt"; echo "FAIL  the idle rule test did not build"; fails=1
fi
cat > "$W/hdr.m" <<'EOF'
#import <Foundation/Foundation.h>
#include "IdlePulse.h"
int main(void) { double at = 0.0; return MSBDIdleEvery(&at, 9.0, 1.0) == 1 ? 0 : 1; }
EOF
if clang -x objective-c -fobjc-arc -Wall -Wextra -Werror -I../common -fsyntax-only "$W/hdr.m" 2> "$W/hdrcc.txt"; then
  echo "PASS  common/IdlePulse.h compiles cleanly as Objective-C ARC (-Wall -Wextra -Werror)"
else
  cat "$W/hdrcc.txt"; echo "FAIL  common/IdlePulse.h Objective-C ARC syntax check"; fails=1
fi

echo "== live timers: NSTimer.fireDate and dispatch_source_t (Foundation, ASan + UBSan)"
cat > "$W/rt.m" <<'EOF'
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <dispatch/dispatch.h>
#include <math.h>
#include <unistd.h>
#include "IdlePulse.h"

static int gChecks = 0, gFails = 0;
static void check(int ok, const char *what) { gChecks++; if (!ok) gFails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); fflush(stdout); }

int main(void) {
    @autoreleasepool {
        __block double changedAt = CACurrentMediaTime();
        __block double prevAt = 0, maxGap = 0, firedAt = 0;
        __block BOOL woke = NO;
        __block NSTimer *timer = nil;
        timer = [NSTimer timerWithTimeInterval:0.15 repeats:YES block:^(NSTimer *t) {
            double now = CACurrentMediaTime();
            if (prevAt > 0) { double gap = now - prevAt; if (gap > maxGap) maxGap = gap; }
            if (woke) firedAt = now;
            prevAt = now;
            double delay = MSBDIdleInterval(now - changedAt, 0.15, 1.0, 0.5);
            t.tolerance = delay > 0.5 ? 0.15 : 0.02;
            t.fireDate = [NSDate dateWithTimeIntervalSinceNow:delay];
        }];
        [[NSRunLoop currentRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
        double t0 = CACurrentMediaTime();
        while (CACurrentMediaTime() - t0 < 6.0 && maxGap < 0.80)
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
        check(maxGap >= 0.80, "NSTimer: a repeating 0.15 s timer backed off to >= 0.80 s (1 s idle) through fireDate");
        double w0 = CACurrentMediaTime();
        woke = YES;
        timer.tolerance = 0.02;
        timer.fireDate = [NSDate date];
        while (firedAt == 0 && CACurrentMediaTime() - w0 < 1.0)
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
        double wlat = firedAt > 0 ? firedAt - w0 : 99.0;
        check(firedAt > 0 && wlat < 0.15, "NSTimer: tolerance reset + fireDate = [NSDate date] woke it in < 0.15 s");
        [timer invalidate];

        dispatch_queue_t q = dispatch_queue_create("test-idletimers", DISPATCH_QUEUE_SERIAL);
        __block dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
        __block double dChanged = CACurrentMediaTime(), dPrev = 0, dMax = 0, dFiredAt = 0;
        __block BOOL dWake = NO, dIdleArmed = NO;
        dispatch_source_set_event_handler(src, ^{
            double now = CACurrentMediaTime();
            double gapNow = dPrev > 0 ? now - dPrev : 0;
            if (gapNow > dMax) dMax = gapNow;
            if (dWake) dFiredAt = now;
            dPrev = now;
            double delay = MSBDIdleInterval(now - dChanged, 0.15, 1.0, 0.5);
            dispatch_source_set_timer(src, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                                      (uint64_t)(delay * NSEC_PER_SEC), 0);
            if (gapNow >= 0.80) dIdleArmed = YES;
        });
        dispatch_source_set_timer(src, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                                  (uint64_t)(0.15 * NSEC_PER_SEC), 0);
        dispatch_resume(src);
        double d0 = CACurrentMediaTime();
        while (CACurrentMediaTime() - d0 < 6.0 && !dIdleArmed) usleep(5000);
        check(dIdleArmed && dMax >= 0.80, "dispatch_source: a 0.15 s timer backed off to >= 0.80 s (1 s idle) through set_timer");
        double dw0 = CACurrentMediaTime();
        dWake = YES;
        dispatch_source_set_timer(src, DISPATCH_TIME_NOW, 0, 0);
        while (dFiredAt == 0 && CACurrentMediaTime() - dw0 < 1.0) usleep(2000);
        double dlat = dFiredAt > 0 ? dFiredAt - dw0 : 99.0;
        check(dFiredAt > 0 && dlat < 0.15, "dispatch_source: re-arming at DISPATCH_TIME_NOW woke it in < 0.15 s");
        dispatch_source_cancel(src);
        usleep(20000);
        printf("%d checks, %d failed\n", gChecks, gFails);
        return gFails ? 1 : 0;
    }
}
EOF
if clang -fobjc-arc -O1 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=undefined -I../common -framework Foundation -framework QuartzCore -o "$W/tidle-rt" "$W/rt.m" 2> "$W/rtcc.txt"; then
  "$W/tidle-rt"; rc=$?
  say $rc "the live NSTimer and dispatch_source timers back off and wake as the rule says"
else
  cat "$W/rtcc.txt"; echo "FAIL  the live timer test did not build"; fails=1
fi

echo "== site and crashmap checks"
if bash "$SELF" --sites "$ROOT"; then :; else fails=1; fi

echo "== repository gates"
if python3 -I "$ROOT/tools/ctornouikit-walk.py" "$ROOT" > "$W/ctor.txt" 2>&1 && grep -q '0 hit(s), 0 other problem(s)' "$W/ctor.txt"; then
  echo "PASS  ctornouikit-walk: $(tail -1 "$W/ctor.txt" | sed 's/^ctornouikit-walk: //')"
else
  tail -5 "$W/ctor.txt"; echo "FAIL  ctornouikit-walk"; fails=1
fi
if python3 -I "$ROOT/tools/crashmap-keys-check.py" "$ROOT/tools/crashmap-rules.txt" "$ROOT" > "$W/cm.txt" 2>&1; then
  echo "PASS  crashmap-keys-check: $(grep -c '^PASS' "$W/cm.txt") checks"
else
  grep '^FAIL' "$W/cm.txt"; echo "FAIL  crashmap-keys-check"; fails=1
fi
if python3 -I "$ROOT/tools/check-crosspart-exports.py" "$ROOT" > "$W/cp.txt" 2>&1; then
  echo "PASS  check-crosspart-exports: $(tail -1 "$W/cp.txt")"
else
  tail -3 "$W/cp.txt"; echo "FAIL  check-crosspart-exports"; fails=1
fi

echo "== made-to-fail copies (each must fail with exit 1 and a FAIL line)"
mk_sites() {   # copy only the touched files (never .git or .theos)
  local dst="$1" f
  rm -rf "$dst"
  mkdir -p "$dst/common" "$dst/dock" "$dst/statusbar" "$dst/tools"
  for f in common/IdlePulse.h dock/RunningDotRule.h dock/RunningIndicator.m \
           statusbar/MSBDBarLayout.x statusbar/MSBDBarLook.x statusbar/MSBDControlCenterToday.x \
           statusbar/MSBDCoreInit.x statusbar/MSBDCoreInternal.h statusbar/MSBDForceQuit.x \
           statusbar/MSBDInputRouter.h statusbar/MSBDInputRouter.x statusbar/MSBDLegacyEngines.x \
           statusbar/MSBDWindowCore.x statusbar/MSBDWindowMinimize.x statusbar/MSBDBarAutoHide.x statusbar/MSBDStageManager.x \
           statusbar/MSBDDisplayRegistry.m statusbar/MSBDNativeWindowFinder.m statusbar/MSBDSystemMenus.m statusbar/MSBDMenuWindow.x \
           common/CrossPartAPI.h \
           tools/crashmap-rules.txt tools/make-crashmap.py; do
    cp "$ROOT/$f" "$dst/$f"
  done
}
mtf_header() {   # $1 what, $2 python mutation on IdlePulse.h
  local d="$W/mh$((k++))" out rc
  mkdir -p "$d/common" "$d/tools"
  cp "$ROOT/common/IdlePulse.h" "$d/common/IdlePulse.h"
  cp "$ROOT/tools/test-idletimers.c" "$d/tools/test-idletimers.c"
  python3 -I - "$d/common/IdlePulse.h" <<PY
import sys
p = sys.argv[1]
with open(p) as f: t = f.read()
$2
assert n != t
with open(p, 'w') as f: f.write(n)
PY
  if ! clang -std=c11 -O0 -Wall -Wextra -Werror -I"$d/common" -o "$d/t" "$d/tools/test-idletimers.c" 2> "$d/cc.txt"; then
    echo "FAIL  mtf header did not compile: $1"; cat "$d/cc.txt"; fails=1; return
  fi
  out=$("$d/t" 2>&1); rc=$?
  if [ "$rc" = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL  '; then
    echo "PASS  caught (behavioral C): $1 ($(printf '%s\n' "$out" | grep -c '^FAIL  ') check(s) fail)"
  else
    echo "FAIL  not caught (behavioral C): $1 (rc=$rc)"; fails=1
  fi
}
mtf_sites() {   # $1 what, $2 python mutation on $d
  local d="$W/m$((k++))" out rc
  mk_sites "$d"
  python3 -I - "$d" <<PY
import sys
d = sys.argv[1]
$2
PY
  out=$(bash "$SELF" --sites "$d" 2>&1); rc=$?
  if [ "$rc" = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL  '; then
    echo "PASS  caught: $1 ($(printf '%s\n' "$out" | grep -c '^FAIL  ') site check(s) fail)"
  else
    echo "FAIL  not caught: $1 (rc=$rc)"; printf '%s\n' "$out" | grep '^FAIL' | head -3; fails=1
  fi
}
k=0
mtf_header "IdlePulse.h: NaN aliased to +0.0 in MSBDIdleMixDouble" "
n = t.replace('bits = 0x7ff8000000000000ULL;', 'bits = 0ULL;', 1)
"
mtf_header "IdlePulse.h: a timer at its full rate counted as at rest" "
n = t.replace('    return sinceChange >= settle;', '    return sinceChange >= 0.0;', 1)
"
mtf_header "IdlePulse.h: MSBDIdleEvery never due" "
n = t.replace('    if (now >= *last && now - *last < every) return 0;', '    if (now >= *last && now - *last < every * 4.0) return 0;', 1)
"
mtf_header "IdlePulse.h: broken tiny-negative phase wrap in MSBDIdleAlignedDelay" "
n = t.replace('double delay = phase < 0.0 ? -phase : (period - phase);', 'if (phase < 0.0) phase += period; if (phase >= period) phase = 0.0; double delay = period - phase;', 1)
"
mk_sites "$W/same"
if bash "$SELF" --sites "$W/same" > "$W/same.txt" 2>&1; then echo "PASS  an unchanged copy passes the site checks (so a copy below fails for its own fault)"
else echo "FAIL  an unchanged copy fails the site checks:"; grep '^FAIL' "$W/same.txt" | head -3; tail -2 "$W/same.txt"; fails=1; fi
mtf_sites "DMTickPlanNext using monotonic now instead of NSDate wall clock" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('MSBDIdleAlignedDelay([[NSDate date] timeIntervalSince1970], 1.0, 0.05)', 'MSBDIdleAlignedDelay(now, 1.0, 0.05)', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "DMScreenPowerResume omitting wake settle & tolerance reset" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('    MSBDIdleTouch(&gDMTickChangedAt, now);\n', '', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "static MSBDIdleWatcherStep (cross-TU link and -Wunused-function)" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('MSBD_INTERNAL void MSBDIdleWatcherStep(uint64_t signature) {', 'static void MSBDIdleWatcherStep(uint64_t signature) {', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "DMPointerBridgePlan without the screen-off gate (overwrites DMGateTimer's park)" "
p = d + '/statusbar/MSBDInputRouter.x'
with open(p) as f: t = f.read()
n = t.replace('    if (MSBDCoreIsScreenOff()) return;   // (screen off: DMGateTimer parked it; never overwrite the park)\n', '', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "DMPointerBridgeStart prefsChanged running tick while screen off" "
p = d + '/statusbar/MSBDInputRouter.x'
with open(p) as f: t = f.read()
n = t.replace('if (!MSBDCoreIsScreenOff()) { DMPointerBridgeTick(); DMPointerBridgeSchedule(); }', 'DMPointerBridgeTick(); DMPointerBridgeSchedule();', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "synchronous DMPointerBridgeTick() inside DMPointerBridgeWake" "
p = d + '/statusbar/MSBDInputRouter.x'
with open(p) as f: t = f.read()
i = t.index('static void DMPointerBridgeWake(void) {'); j = t.index('\n}\n', i) + 3
n = t[:i] + 'static void DMPointerBridgeWake(void) { DMPointerBridgeTick(); }\n' + t[j:]
with open(p, 'w') as f: f.write(n)
"
mtf_sites "unconditional MSBDIdleWakeAll() on a suspended launch" "
p = d + '/statusbar/MSBDWindowCore.x'
with open(p) as f: t = f.read()
n = t.replace('    if (!suspended) MSBDIdleWakeAll();   // (a background / suspended launch is not an open: the idle timers stay backed off)', '    MSBDIdleWakeAll();', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "a touch no longer reported to the timers" "
p = d + '/statusbar/MSBDBarAutoHide.x'
with open(p) as f: t = f.read()
n = t.replace('MSBDIdleActivity();', '', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "the timers rest without the touch hook" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('    if (!MSBDIdleMayRest()) return YES;', '    if (0 && !MSBDIdleMayRest()) return YES;', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "a touch that leaves the Dock's dots at rest" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('if (gDMIdleSees) DMTickDockDotsPace();', '', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "a change between light and dark that wakes nobody" "
p = d + '/statusbar/MSBDBarLayout.x'
with open(p) as f: t = f.read()
n = t.replace('logo = [DMBarLogo new];', 'logo = [UILabel new];', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "the timers rest while a desktop of ours is up on a display" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('return gDMIdleSees && !DMIdleDeskUp() && !DMIdleAssisted();', 'return gDMIdleSees && !DMIdleAssisted();', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "the hint's look counted in ticks again" "
p = d + '/statusbar/MSBDStageManager.x'
with open(p) as f: t = f.read()
n = t.replace('MSBDIdleEvery(&', 'DMEveryFourth(&', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "Aerial 5's pass backs off between commits again" "
p = d + '/statusbar/MSBDLegacyEngines.x'
with open(p) as f: t = f.read()
n = t.replace('else DMA5AnswerFitPass(st, now);', 'else if (MSBDIdleEvery(&gone, now, 1.0)) DMA5AnswerFitPass(st, now);', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "the pointer pushed to the top edge read once a second" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('DMIdleHold() || DMBarRevealWatching() ? 0.2', 'DMIdleHold() ? 0.2', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "an open folder that lets the looks rest" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace(' || MSBDCoreHomeFolderOpenNow() ', ' ', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "an open App Library that lets the looks rest on iPadOS 15" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace(' || (!gLibraryTransitionHooked && DMLibraryVisible());', ';', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "VoiceOver that lets the looks rest" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace(' && !DMIdleAssisted();', ';', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "Home seen by one hook only" "
p = d + '/statusbar/MSBDLegacyEngines.x'
with open(p) as f: t = f.read()
n = t.replace('    MSBDIdleWakeAll();   // (Home, an app', '    // (Home, an app', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "the settings read every 30 s counted as a change" "
p = d + '/statusbar/MSBDInputRouter.x'
with open(p) as f: t = f.read()
n = t.replace('        lastPrefs = CACurrentMediaTime();', '        lastPrefs = CACurrentMediaTime(); MSBDIdleTouch(&gDMPtrChangedAt, lastPrefs);', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "all looks in one frame after a rest" "
p = d + '/statusbar/MSBDCoreInit.x'
with open(p) as f: t = f.read()
n = t.replace('DMTickWakeAfter(0.05);', 'MSBDIdleTickWake();', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"
mtf_sites "crashmap-rules.txt missing DMTickArm block rule (misclassified as windowingEnabled)" "
p = d + '/tools/crashmap-rules.txt'
with open(p) as f: t = f.read()
n = t.replace('|DMTick(Arm|WakeAfter|PlanNext|Signature|DockDots(Refresh|Pace)|SigString)|DMWatcherWakeNow', '', 1)
assert n != t
with open(p, 'w') as f: f.write(n)
"

# ctornouikit start-guard mutation: copy only source dirs + tools/ctornouikit-walk.py (never .git or .theos)
d="$W/m$((k++))"
mkdir -p "$d/tools"
cp "$ROOT/tools/ctornouikit-walk.py" "$d/tools/ctornouikit-walk.py"
for sub in appbridge brightnesskey ccmodule chargehelper common dock ejecthelper forcequitmenu graveescape loader macsettings mixaudio popupguard prewarmblock spotlight statusbar tabmute volumeglobe; do
  [ -d "$ROOT/$sub" ] && cp -R "$ROOT/$sub" "$d/$sub"
done
cp "$ROOT/tools/crashmap-rules.txt" "$ROOT/tools/make-crashmap.py" "$d/tools/"
python3 -I - "$d/dock/RunningIndicator.m" <<'PY'
import sys
p = sys.argv[1]
with open(p) as f: t = f.read()
old = '        if (passNow && !blank) { gRIChangedAt = CACurrentMediaTime(); gRILastDelay = 0; }\n        if (passNow && !blank) RIResyncDock();'
new = '        if (passNow && !blank) { gRIChangedAt = CACurrentMediaTime(); gRILastDelay = 0; RIResyncDock(); }'
n = t.replace(old, new, 1); assert n != t
with open(p, 'w') as f: f.write(n)
PY
out=$(bash "$SELF" --sites "$d" 2>&1); rc=$?
cout=$(python3 -I "$d/tools/ctornouikit-walk.py" "$d" 2>&1); crc=$?
if [ "$rc" = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL  ' && [ "$crc" != 0 ] && printf '%s\n' "$cout" | grep -q '^FAIL  .*start guard of DMStartRunningIndicatorPoll is gone'; then
  echo "PASS  caught: braced RunningIndicator guard line (site check fails, rc=1; ctornouikit-walk: start guard gone, rc=$crc)"
else
  echo "FAIL  not caught: braced RunningIndicator guard line (sites rc=$rc, ctornouikit rc=$crc)"; printf '%s\n' "$out" | grep '^FAIL' | head -2; printf '%s\n' "$cout" | tail -3; fails=1
fi

[ $fails = 0 ] && echo "test-idletimers: all pass" || echo "test-idletimers: FAILED"
exit $fails
