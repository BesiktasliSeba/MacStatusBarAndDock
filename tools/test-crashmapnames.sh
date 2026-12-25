#!/bin/bash
# test-crashmapnames.sh: what the crash guard turns off for a crash in named functions of MacStatusBarCore (tools/crashmap-rules.txt), read as the package's
# build reads it (tools/make-crashmap.py): each function's own place in the source, its section, then the rules. Without a build. For functions that
# stood under another feature's header, or run although the switch named for them is off (1.9.5.2); then made-to-fail copies of the rules.
# (CRASHMAP_RULES: another copy, e.g. the rules before a repair.)
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
cat > "$W/names.py" <<'PY'
import json, os, re, sys
rules, root = sys.argv[1], sys.argv[2]
src = open(os.path.join(root, 'tools/make-crashmap.py'), errors='replace').read().rstrip()
g = {'__name__': 'names'}
exec(compile(src[:-len('main()')] if src.endswith('main()') else src, 'make-crashmap.py', 'exec'), g)
_, images, rs, _ = g['load_rules'](rules)
hits = [0] * len(rs)
seen = {}   # (where each function stands, kept for the copies of the rules: the source is the same)
if os.path.exists(sys.argv[3]):
    seen = json.load(open(sys.argv[3]))
def line_of(symbol, text):
    hook = re.match(r'__logos_method\$(\w+)\$(\w+)\$(\w+)', symbol)   # (a hook: its method's line in its %group and %hook)
    if hook:
        group = '_ungrouped'
        for i, t in enumerate(text):
            if t.startswith('%group'):
                group = t.split()[1]
            if group == hook.group(1) and re.match(r'%%hook\s+%s\b' % hook.group(2), t):
                return next((k + 1 for k in range(i, len(text)) if re.match(r'[-+]\s*\([^)]*\)\s*%s\b' % hook.group(3), text[k])), None)
        return None
    method = re.match(r'(?:___\d+)?[-+]\[(\w+) (\w+)', symbol)   # (a method, or a block in it: the method's line in its class)
    if method:
        at = next((i for i, t in enumerate(text) if re.match(r'@implementation\s+%s\b' % method.group(1), t)), None)
        return at is not None and next((k + 1 for k in range(at, len(text)) if re.match(r'[-+]\s*\([^)]*\)\s*%s\b' % method.group(2), text[k])), None) or None
    plain = re.sub(r'(_block_invoke.*|\.cold\.\d+)$', '', symbol).lstrip('_')
    return next((i for i, t in enumerate(text, 1) if re.match(r'(static|MSBD_\w+|__attribute__|BOOL|int|void)\b.*\b%s\(.*\{' % re.escape(plain), t)), None)
def of(symbol, fname):   # the symbol as the linker has it; its line: where the function (a block's: the one around it) stands
    if symbol not in seen:
        sb = next(d for d in (os.path.join(root, n) for n in ('statusbar', 'macsettings', 'common', 'volumeglobe')) if os.path.exists(os.path.join(d, fname)))
        at = line_of(symbol, open(os.path.join(sb, fname), errors='replace').read().split('\n'))
        seen[symbol] = [g['origin_of'](sb, fname, at), g['section_of'](sb, fname, at)] if at else None
    if not seen[symbol]:
        return 'NOT FOUND'
    where, section = seen[symbol]
    image = 'MacLockScreen' if fname.startswith('MacLock') else 'VolumeGlobeTweak' if fname == 'VolumeGlobe.x' else 'MacStatusBarCore'
    return g['classify'](image, symbol, tuple(where) if isinstance(where, list) else where, section, rs, images[image]['target'], hits)
rows = [
 ('an extended display\'s empty desktop, whoever asks for it: passed over, the frame that asked decides', 'transparent',
  [('_DMMSWSMRequestEmpty', 'MSBDMacSwitcher.m'), ('___DMMSWSMRequestEmpty_block_invoke_2', 'MSBDMacSwitcher.m'), ('_DMMSWSMStateNamesGone', 'MSBDMacSwitcher.m'), ('_DMMSWSMStateStage', 'MSBDMacSwitcher.m'), ('_MSBDMSW_DMMSWSMRequestEmpty', 'MSBDMacSwitcher.m')]),
 ('  ... the menu bar there that asks: each display\'s own menu bar', 'barPerDisplay', [('_DMBarFrontTVEmpty', 'MSBDDisplayRegistry.m'), ('_DMBarFrontTVLeaveFirst', 'MSBDDisplayRegistry.m'), ('___DMBarFrontTVLeaveStep_block_invoke', 'MSBDDisplayRegistry.m')]),
 ('  ... the Mac Switcher itself: its own switch', 'macSwitcher', [('_DMMSWSMApply', 'MSBDMacSwitcher.m')]),
 ('the windows\' watcher, which runs with every engine: the status bar', 'stock', [('_DMSyncWindowsSignature', 'MSBDWindowMinimize.x'), ('_DMSigString', 'MSBDWindowMinimize.x')]),
 ('the host of a helper process in the Memory Menu: the Memory Menu', 'memoryMenu', [('_DMMemHostPidForHelper', 'MSBDSystemUtilities.m'), ('_DMMemHostForgetGone', 'MSBDSystemUtilities.m'), ('_DMMemLastWindowStillGoes', 'MSBDSystemUtilities.m')]),
 ('the Mac pointer\'s bridge, which runs with the stock status bar too: the part', 'part',
  [('_DMPointerBridgeTick', 'MSBDInputRouter.x'), ('_DMPointerBridgePlan', 'MSBDInputRouter.x'), ('_DMPointerBridgeWake', 'MSBDInputRouter.x'), ('_DMPointerBridgeStart', 'MSBDInputRouter.x'), ('___DMPointerBridgeStart_block_invoke_2', 'MSBDInputRouter.x'), ('_MSBDInput_DMPointerBridgeStart', 'MSBDInputRouter.x')]),
 ('an app\'s iPad window that goes to an extended display on iPadOS 15: that display\'s switch', 'extendDisplay15',
  [('_DMExt15HideStageNow', 'MSBDLegacyEngines.x'), ('_MSBExt15StageMinimize', 'MSBDLegacyEngines.x'), ('_MSBExt15EngineState', 'MSBDWindowCore.x')]),
 ('a window let go at the screen\'s edge, its later steps too: Drag Windows to Screen Edges to Tile', 'tileByEdgeDrag',
  [('_DMSMTilePoint', 'MSBDStageDragResize.x'), ('_DMSMTileLetGo', 'MSBDStageDragResize.x'), ('___DMTileMoveTo_block_invoke', 'MSBDWindowState.x'), ('___DMTileMoveTo_block_invoke_2', 'MSBDWindowState.x'), ('___MSBDDisplayWinTileDrag_block_invoke', 'MSBDNativeWindowDisplay.h'), ('_DMSMTileLetGo.cold.1', 'MSBDStageDragResize.x')]),
 ('the arrow on the Dock\'s menus, which stays with the stock status bar: the part', 'part',
  [('_DMCtxPlaceArrow', 'MSBDMenuLooks.x'), ('_DMCtxGetPlace', 'MSBDMenuLooks.x'), ('_DMCtxSideOrderTopDown', 'MSBDMenuLooks.x'), ('_DMPreviewFallbackContainer', 'MSBDMenuLooks.x'), ('__logos_method$DockMenuArrow$_UIContextMenuView$layoutSubviews', 'MSBDMenuLooks.x')]),
 ('  ... the Control Center tiles there, both ways they are started, and the style told to Settings: the part', 'part',
  [('__logos_method$StockCCTiles$SBControlCenterWindow$setHidden$', 'MSBDControlCenterToday.x'), ('__logos_method$StockCCTilesController$SBControlCenterController$_willPresent', 'MSBDControlCenterToday.x'), ('__logos_method$StockCCTilesController$SBControlCenterController$_didDismiss', 'MSBDControlCenterToday.x'), ('_DMCCStyleInit', 'MSBDControlCenterToday.x')]),
 ('notifications in the Today panel, every hook that notes one: Notifications in Today View', 'todayNotifications',
  [('__logos_method$DMTNWatch$NCNotificationMasterList$insertNotificationRequest$', 'MSBDControlCenterToday.x'), ('__logos_method$DMTNDispatch$NCNotificationDispatcher$postNotificationWithRequest$', 'MSBDControlCenterToday.x')]),
 ('the Today View in our panel, its list and its header, and the Home Screen\'s own one kept shut: Clock Opens Today View', 'clockOpensToday',
  [('__logos_method$TodayKeepOffset$SBTodayViewController$_updateScrollViewContentInset', 'MSBDControlCenterToday.x'), ('__logos_method$TodayKeepHeader$SBTodayViewController$_updateHeaderVisibility', 'MSBDControlCenterToday.x'), ('_DMTodayKeepOffsetInit', 'MSBDControlCenterToday.x'), ('__logos_method$MSBDControlCenterMain$SBIconController$allowsHomeScreenOverlay', 'MSBDControlCenterToday.x')]),
 ('an icon tapped, a link or a Spotlight result: the two hooks every one of them passes, and a kept one\'s way on: passed over', 'transparent',
  [('__logos_method$QuitTapHold$SBUIController$activateApplication$fromIcon$location$activationSettings$actions$', 'MSBDWindowCore.x'), ('__logos_method$QuitOpenHold$SBMainWorkspace$_handleOpenApplicationRequest$options$activationSettings$origin$withResult$', 'MSBDWindowCore.x'), ('_DMOpenRequestKept', 'MSBDWindowCore.x'), ('___DMOpenRequestKept_block_invoke', 'MSBDWindowCore.x')]),
 ('  ... what they ask while an app\'s quit ends, with windowing off too: the status bar', 'stock', [('_DMOpenRequestWaits', 'MSBDWindowCore.x'), ('_DMIconTapAgain', 'MSBDWindowCore.x'), ('___DMIconTapAgain_block_invoke_2', 'MSBDWindowCore.x'), ('-[MSBDHeldAnswer dealloc]', 'MSBDWindowCore.x')]),
 ('Tint Resize Handles told to the apps, at every start and with the stock status bar too: the part', 'part', [('_DMTintSwitchSay', 'MSBDCoreInit.x')]),
 ('hooks that only pass on a touch, a key or a tap: passed over, never the reason by themselves', 'transparent',
  [('_DMBarRevealSendEvent', 'MSBDBarAutoHide.x'), ('__logos_method$WindowingOff$SBIconView$_handleTap', 'MSBDWindowCore.x')]),
 ('  ... what the menu bar over a full-screen app does with that touch: the status bar', 'stock', [('_DMBarRevealSeeTouches', 'MSBDBarAutoHide.x'), ('_DMBarRevealInit', 'MSBDBarAutoHide.x')]),
 ('the Dock at an app\'s start with Stage Manager on: the windows', 'windowingEnabled',
  [('__logos_method$EngineDockTurn$SBToAppsWorkspaceTransaction$transactionWillBeginLayoutTransition$', 'MSBDWindowCore.x'), ('__logos_method$EngineDockTurn$SBFloatingDockBehaviorAssertion$initWithFloatingDockController$', 'MSBDWindowCore.x')]),
 ('the Lock Screen\'s hook that every touch passes (Group Notifications by App): passed over', 'transparent',
  [('__logos_method$MLGroupNotifs$UIApplication$sendEvent$', 'MacLockScreen.x')]),
 ('  ... what it notes of a press, and the part\'s other hooks: the Mac Lock Screen', 'macLockScreen',
  [('_MLNotifNotePress', 'MacLockNotifView.h'), ('__logos_method$MLGroupNotifs$CSCombinedListViewController$viewDidLoad', 'MacLockScreen.x')]),
 ('the volume keys\' hooks, on every key\'s way down and up: passed over', 'transparent',
  [('__logos_method$_ungrouped$SpringBoard$presses%s$withEvent$' % n, 'VolumeGlobe.x') for n in ('Began', 'Ended', 'Cancelled')]),
 ('  ... the volume\'s step itself: the part', 'part', [('_DMGlobeVolumePress', 'VolumeGlobe.x'), ('_DMGlobeVolumeRelease', 'VolumeGlobe.x')]),
 ('web apps in SpringBoard, the hooks on every app\'s opening, icon menu and uninstall: passed over', 'transparent',
  [('_WDGuardOpenRequest', 'MSBDWebAppDock.m'), ('_WDGuardActivate', 'MSBDWebAppDock.m'), ('_WDGuardLaunch', 'MSBDWebAppDock.m'), ('_WLOpenRequest', 'MSBDWebAppLinks.m'), ('_WHCapability', 'MSBDWebAppHome.m'),
   ('_WHRequest', 'MSBDWebAppHome.m'), ('_WHUninstallApp', 'MSBDWebAppHome.m'), ('_WHItems', 'MSBDWebAppHome.m'), ('_WHActivate', 'MSBDWebAppHome.m'), ('_WHActivatePod', 'MSBDWebAppHome.m')]),
 ('  ... what they do for a web app, which runs with the stock status bar too: the part', 'part',
  [('_WDEngineAgeCheck', 'MSBDWebAppDock.m'), ('_WDGuardInstall', 'MSBDWebAppDock.m'), ('_WHAskDelete', 'MSBDWebAppHome.m'), ('_WHActivated', 'MSBDWebAppHome.m'), ('___WHRequest_block_invoke', 'MSBDWebAppHome.m'),
   ('_WLOpen', 'MSBDWebAppLinks.m'), ('___WLOpenRequest_block_invoke', 'MSBDWebAppLinks.m'), ('_WUEvaluate', 'MSBDWebAppUnload.m'), ('_WUHelperDecide', 'MSBDWebAppUnload.m')]),
 ('  ... the rules in their headers, which other code asks too: whoever asked decides', 'transparent',
  [('_MSBDWebAppIsID', 'WebAppsRule.h'), ('_MSBDWebAppRecordRead', 'WebAppRecord.h'), ('_MSBDWebAppUnloadVerdictFor', 'WebAppUnload.h'), ('_MSBDWebLinkTaken', 'WebAppLinks.h'), ('_MSBDWebAppHelperVerdictFor', 'WebAppHiddenHelperRule.h')]),
 ('a Stage Manager window\'s title bar and its lights, which stand after the tiling\'s own header: Turn Off Traffic Lights', 'hideTrafficLights',
  [('-[DMSMTitleBar initWithFrame:]', 'MSBDStageDragResize.x'), ('-[DMSMTitleBar dm_light:]', 'MSBDStageDragResize.x'), ('-[DMSMTitleBar dm_pan:]', 'MSBDStageDragResize.x'), ('_DMSwitcherEnvOfScene', 'MSBDStageDragResize.x'), ('_DMSwitcherObjCall', 'MSBDStageDragResize.x')]),
 ('what is said of Aerial at rest and of a tap handed to it: the windows', 'windowingEnabled',
  [('_MSBDAerialRestSay', 'AerialRest.h'), ('_MSBDAerialTapBegins', 'AerialTap.h'), ('_MSBDAerialTapEnds', 'AerialTap.h')]),
 ('the answer kept while an app\'s quit ends, its last block too: the status bar', 'stock', [('-[MSBDHeldAnswer take]', 'MSBDWindowCore.x'), ('___25-[MSBDHeldAnswer dealloc]_block_invoke', 'MSBDWindowCore.x')]),
 ('Stage Manager\'s stages and the Home Bar: the windows, which take that hook along whether the Home Bar is on or off', 'windowingEnabled', [('_DMSMStageHomeBar', 'MSBDStageManager.x'), ('_DMSMHookStageHomeBar', 'MSBDStageManager.x')]),
]
bad = 0
for what, want, names in rows:
    got = [(n, of(n, f)) for n, f in names]
    wrong = ['%s: %s' % (n, t) for n, t in got if t != want]
    print('%s  %s (%s)%s' % ('FAIL' if wrong else 'PASS', what, want, ' -- ' + ', '.join(wrong) if wrong else ''))
    bad += bool(wrong)
json.dump(seen, open(sys.argv[3], 'w'))
sys.exit(1 if bad else 0)
PY
rc=0; R=${CRASHMAP_RULES:-crashmap-rules.txt}
python3 -I "$W/names.py" "$R" .. "$W/where" || rc=1
if [ -z "$CRASHMAP_RULES" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {
    sed -E "$2" "$R" > "$W/r"; if cmp -s "$R" "$W/r"; then echo "FAIL  \"$1\": nothing changed"; rc=1; return; fi
    if python3 -I "$W/names.py" "$W/r" .. "$W/where" > "$W/out" 2>&1; then echo "FAIL  not caught: $1"; rc=1; elif grep -q '^FAIL' "$W/out"; then echo "PASS  caught: $1"; else echo "FAIL  \"$1\": the rules could not be read"; rc=1; fi
  }
  mtf "the empty desktop's rule gone (the Mac Switcher, off, then the whole part)" '/DMMSWSM\(RequestEmpty\|StateNamesGone/d'
  mtf "the pointer bridge's rule gone (Stock status bar mode, where it runs on)" '/\(MSBDInput_\)\?DMPointerBridge\[A-Z\]/d'
  mtf "the watcher's functions under the header they stand after" 's/\|DMSyncWindowsSignature\|DMSigString//'
  mtf "the Memory Menu without its hosts" 's/\|Open\|Host\)/|Open)/'
  mtf "a tiled window's later steps under the window engines" 's/^(sym .*\|XTVTile\(LetGo\|Note\)\|MSBDDisplayWinTileDrag\)).*\$ tileByEdgeDrag$/\1$ tileByEdgeDrag/'
  mtf "the Dock menus' arrow under the status bar" 's/\|the.sMac.s.sarrow[^|]*\|/|/; s/\(DockMenuArrow\|/(/; s/\|DockMenuArrow\|/|/'
  mtf "the second pair of Control Center tile hooks under the status bar" 's/StockCCTiles\(Controller\)\?/StockCCTiles/'
  mtf "the notes of a new notification under the status bar" 's/DMTN\(Watch\|Dispatch\)/DMTNWatch/'
  mtf "the Home Screen's own Today View under the windows" 's/(ControlCenterMain.*SBIconController.*) clockOpensToday$/\1 windowingEnabled/'
  mtf "the touches passed on blamed for what stands below them" '/DMBarRevealSendEvent/d'
  mtf "the Dock at an app's start under the status bar" 's/\|EngineDockTurn//'
  mtf "a touch on the Lock Screen blamed on the Mac Lock Screen" '/^sym MacLockScreen .*sendEvent/d'
  mtf "a key let go blamed on the volume keys" 's/presses\(Began\|Ended\|Cancelled\)/pressesBegan/'
  mtf "the web apps' hooks blamed for what stands below them" '/WDGuard\(OpenRequest/d'
  mtf "the web apps' files under the status bar" '/MSBDWebApp\(Dock/d'
  mtf "their headers under the status bar" '/\^WebApp\(sRule/d'
  mtf "a tap on an icon blamed for what stands below it" 's/\(QuitTapHold\|QuitOpenHold\)/(QuitOpenHold)/'
  mtf "a kept link that goes on blamed for what SpringBoard does with it" 's/\|\^_\*DMOpenRequestKept\) transparent/) transparent/'
  mtf "what the two ask under the windows, which may be off" 's/^(sym .*DMOpenRequestWaits.*) stock$/\1 windowingEnabled/'
  mtf "a tiled window's split-off part under the windows" 's/^(sym .*DisplayWinTileDrag\)\(_block.*)\(\\\.cold\\\.\[0-9\]\+\)\?\$ tileByEdgeDrag$/\1$ tileByEdgeDrag/'
  mtf "Tint Resize Handles under Clock Opens Today View" '/DMTintSwitchSay/d'
  mtf "a window's title bar under the window engines" '/^sec MacStatusBarCore traffic.slights/d'
  mtf "Aerial's rest and taps under the status bar" 's/\|AerialRest\|AerialTap//'
  mtf "the kept answer's last block under the windows" 's/_\*\[0-9\]\*-(.*MSBDHeldAnswer)/-\1/'
  mtf "the way to that display under the window engines" 's/\(PanelW\|HideStageNow\)/PanelW/'
fi
[ $rc = 0 ] && echo "test-crashmapnames: all pass" || echo "test-crashmapnames: FAILED"
exit $rc
