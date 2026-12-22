#!/bin/bash
# Mac test of the Settings search following our pages' hide rules (1.7.9, KT): the rule (common/OwnPageRows.h, test-ownpagerows.m) over the real
# plists of the Status Bar, Windows & Multitasking, Desktop and Dock pages in each state the pages leave rows out in; and, in the code as built,
# that the pages and the search ask the same readers and lists (common/OwnPageState.h): the search does not copy the pages' conditions.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/t" test-ownpagerows.m
"$W/t" ../statusbar/macstatusbarprefs/Resources ../dock/dockmagnificationprefs/Resources
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
P=../statusbar/macstatusbarprefs/MSBRootListController.m; OPC=../statusbar/macstatusbarprefs/MSBOptimizePerformanceController.m; DP=../dock/dockmagnificationprefs/DMRootListController.m; R=../common/OwnPageRows.h; ST=../common/OwnPageState.h
S=../common/TweakSpotlight.h; L=../common/LineSwitch.h; I=../common/TweakIndex.h; T=../macsettings/TweakSearch.x
check "the search (and Spotlight's Tweak Settings) list our pages' rows as the pages show them now, with the state the pages read" \
  "grep -q 'return rows.count ? MSBDOwnRowsShown(rows, MSBDOwnPagesNow()) : rows;' $S && grep -q '#import \"OwnPageState.h\"' $S"
check "  ... the state from the pages' own readers: the stored style and Finder, the line switches, the Control Center Style, the 17 / 18 checks, the engine the row shows" \
  "awk '/^static inline MSBDOwnPages MSBDOwnPagesNow\\(void\\) \\{/,/^}/' $ST > \$W/now && grep -q 's.stockBar = MSBDStockBarStored();' \$W/now && grep -q 's.barLine = MSBDLineEnabled(@\"MacStatusBar\");' \$W/now \
   && grep -q 's.dockLine = MSBDLineEnabled(@\"MacDock\");' \$W/now && grep -q 's.finder = MSBDFinderStored();' \$W/now && grep -q 's.ccStyle = MSBDCCStyleNow(YES);' \$W/now \
   && grep -q 's.focus18Failed = MSBDFocusLock18Failed();' \$W/now && grep -q 's.desktopFailed = MSBDDesktopRowsFailed();' \$W/now && grep -q 'NSString \\*engine = MSBDEngineShownWithoutRow();' \$W/now \
   && grep -q \"s.engineWorks = !\\[engine isEqualToString:@\\\"none\\\"\\] && MSBDEngineState(engine) == 2;\" \$W/now && grep -q 's.batteryUseOff = gMSBDOwnBatteryUseOff ? gMSBDOwnBatteryUseOff() : NO;' \$W/now"
check "the Status Bar / Windows / Desktop pages read the same: the stored style and Finder, the engine's state and the engine shown" \
  "grep -q 'static BOOL MSBStockBarStored(void) { return MSBDStockBarStored(); }' $P && grep -q 'static BOOL MSBFinderStored(void) { return MSBDFinderStored(); }' $P \
   && grep -q 'static int MSBEngineState(NSString \\*engine) { return MSBDEngineState(engine); }' $P && grep -q 'static NSString \\*MSBEngineShown(id value, NSArray \\*offered) { return MSBDEngineShown(value, offered); }' $P \
   && grep -q 'static NSString \\*MSBEngineShownWithoutRow(void) { return MSBDEngineShownWithoutRow(); }' $P && ! grep -q 'MSBDEngineFileTested(lib, path)' $P"
check "  ... and leave rows out by the same conditions and lists: Control Center's size and Hide Grabber (the style), the desktop's rows and the Mac Switcher (17 / 18), the Wi-Fi Menu (18)" \
  "grep -q 'static int MSBCCStyleShown(void) { return MSBDCCStyleNow(YES); }' $P && grep -q 'int ccStyle = MSBCCStyleShown();' $P \
   && grep -q 'BOOL sizeSlider = MSBDCCSizeRowShown(ccStyle, MSBStockBarStored()), grabber = ccStyle == kMSBDCCStyleStock;' $P \
   && grep -q 'isEqual:kMSBDCCScaleKey\\] && !sizeSlider) || (\\[spec.identifier isEqualToString:kMSBDCCGrabberRowID\\] && !grabber)) \\[kept removeObject:spec\\];' $P \
   && grep -q 'BOOL noFocus18 = MSBDFocusLock18Failed();' $P && grep -q 'BOOL desktopFailed = MSBDDesktopRowsFailed();' $P \
   && grep -q 'if ((desktopFailed && MSBDDesktopCheckRow(\\[spec propertyForKey:@\"key\"\\], spec.identifier))' $P && grep -q '(noFocus18 && \\[\\[spec propertyForKey:@\"key\"\\] isEqual:kMSBDMacSwitcherKey\\])' $P \
   && grep -q 'inGroup = \\[spec.identifier isEqualToString:kMSBDMacSwitcherGroupID\\];' $P && grep -q '^		if (MSBDFocusLock18Failed()) {' $P && grep -q 'hiding = \\[sp.identifier isEqualToString:kMSBDWiFiGroupID\\];' $P"
check "  ... the engine's groups (the Windows group, the resize handles, Window Size and Double-Tap a Title Bar to kept with Stage Manager, Resize Handles, Resize Apps), Keep Tailspin Off; Report a Problem never left out (305: on Optimize Performance, which leaves out only its Diagnostics and Activity Monitor groups, by the search's rule)" \
  "[ \$(grep -c 'hiding = \\[sp.identifier isEqualToString:kMSBDWindowsGroupID\\];' $P) = 2 ] && grep -q 'BOOL itsToo = MSBDStageManagerKeepsRow(MSBDRowRuleKey(\\[sp propertyForKey:@\"key\"\\], sp.identifier));' $P \
   && grep -qF 'if (![sp.identifier isEqualToString:kMSBDStripSwipeRowID] && ![[sp propertyForKey:@\"key\"] isEqual:kMSBDResizeHandlesKey]) [kept addObject:sp];' $P && grep -qF 'if (![[sp propertyForKey:@\"key\"] isEqual:kMSBDResizeRowKey]) [kept addObject:sp];' $P \
   && ! grep -q 'kMSBDReportRowID' $P && grep -qF 'BOOL barRows = MSBDOptPerfBarRowsShown(MSBDLineEnabled(@\"MacStatusBar\"), MSBDStockBarStored());' $OPC \
   && grep -qF 'if (sp.cellType == PSGroupCell) skippingGroup = !barRows && MSBDOptPerfBarGroup(ident);' $OPC && grep -qF 'if (skippingGroup) continue;' $OPC && grep -qF 'if (MSBDBarOffKeepsRow(sp.identifier) || (sp.cellType == PSGroupCell && [sp.identifier isEqualToString:kMSBDAdvancedGroupID])) [kept addObject:sp];' $P"
check "the Dock page: no Finder group with Finder off, Finder read the same way; the line switch's rows go with it (LineSwitch.h, the index's line)" \
  "grep -q 'if (!MSBDFinderStored()) for (PSSpecifier \\*sp in \\[specs copy\\]) if (\\[sp.identifier isEqual:kMSBDDockFinderRowID\\] || \\[sp.identifier isEqual:kMSBDDockFinderGroupID\\]) \\[specs removeObject:sp\\];' $DP \
   && grep -q 'isEqualToString:@\"MSBD_LINE\"\\]) { at = i; break; }' $L && grep -q '#define kMTILineRowID @\"MSBD_LINE\"' $I && grep -q '#define kMSBDLineRowID      @\"MSBD_LINE\"' $R \
   && plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sys.exit(0 if [x.get(\"lineName\") for x in it if x.get(\"id\")==\"MSBD_LINE\"]==[\"MacStatusBar\"] else 1)' \
   && plutil -convert json -o - ../dock/dockmagnificationprefs/Resources/Root.plist | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; sys.exit(0 if [x.get(\"lineName\") for x in it if x.get(\"id\")==\"MSBD_LINE\"]==[\"MacDock\"] else 1)'"
check "the index records each row's group, the group's stockHides (a page's rows also its link's group's; 1.8.6: a row's own, Prewarm Apps in Advanced), its key and whether it is below its page's line switch" \
  "awk '/^- \\(void\\)walkItems:/,/^}/' $I > \$W/walk && grep -q 'groupID = MTIStr(it\\[@\"id\"\\]); groupStock = ' \$W/walk && grep -q 'e.groupID = groupID; e.stockHides = groupStock || rowStock || self.underStock; e.key = MTIStr(it\\[@\"key\"\\]); e.belowLine = self.belowLine;' \$W/walk \
   && grep -q 'self.underStock = wasUnder || groupStock;' \$W/walk && grep -q 'self.underStock = wasUnder;' \$W/walk \
   && grep -q 'if (depth == 2 && \\[MTIStr(it\\[@\"id\"\\]) isEqualToString:kMTILineRowID\\]) self.lineNext = YES;' \$W/walk && awk '/^- \\(void\\)addPage:/,/^}/' $I | grep -q 'self.belowLine = NO; self.lineNext = NO; self.underStock = NO;'"
check "Sleep Guard only where our Battery Use group is on Battery Health, as our own battery parts decided once Apple's pages loaded" \
  "grep -q 'gMSBDOwnBatteryUseOff = MTSBatteryUseOff;' $T && grep -q 'static BOOL MTSBatteryUseOff(void) { return MSBHPageVerdict() == 1 || MSBUGroupVerdict() == 1; }' $T \
   && grep -q '{ gMSBHVerdict = 1; MSBHLog(@\"no row builder or isiPhone: Apple.s page untouched\"); return; }' ../macsettings/BatteryHealth.x && grep -q '^    gMSBHVerdict = 2;' ../macsettings/BatteryHealth.x \
   && grep -q '{ gMSBUVerdict = 1; return; }' ../macsettings/BatteryUse.x && grep -q '^    gMSBUVerdict = 2;' ../macsettings/BatteryUse.x"
check "Double-Tap a Title Bar to stays with Stage Manager as the engine, on the page and in the search (GitHub #11): the rule's key is the setting's and the page row's, and Stage Manager's windows have our title bar's double tap" \
  "grep -q '#define kMSBDTitleDoubleTapRowKey @\"titleBarDoubleTap\"' $R && grep -q '#define kMSBDTitleDoubleTapKey \"titleBarDoubleTap\"' ../statusbar/TitleBarRule.h \
   && awk '/^static inline BOOL MSBDStageManagerKeepsRow\\(NSString \\*key\\) \\{/,/^}/' $R | grep -q '\\[key isEqualToString:kMSBDTitleDoubleTapRowKey\\]' \
   && grep -q '(s.stageManagerEngine && !MSBDStageManagerKeepsRow(key))' $R && grep -q 'BOOL itsToo = MSBDStageManagerKeepsRow(MSBDRowRuleKey(\\[sp propertyForKey:@\"key\"\\], sp.identifier));' $P \
   && grep -q 'case kDMTitleSM: {' $W/m07view.x && grep -q 'act = ^(NSString \\*why) { DMTitleTapSMWindow(key, why); };' $W/m07view.x \
   && plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Windows.plist | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; g=None; r=[]
for x in it:
    g = x.get(\"id\") if x.get(\"cell\")==\"PSGroupCell\" else g
    r += [g] if x.get(\"key\")==\"titleBarDoubleTap\" and x.get(\"id\")==\"TITLE_BAR_DOUBLE_TAP\" else []
sys.exit(0 if r==[\"WINDOWS_GROUP\"] else 1)'"
check "with no working engine Double-Tap a Title Bar to stays, as Finder's and TextEdit's windows use it: on the page, in its group with a line saying so, and in the search; the rest of the Windows group goes (1.8.3.1)" \
  "grep -q 'static inline BOOL MSBDNoEngineKeepsRow(NSString \\*key) { return \\[key isEqualToString:kMSBDTitleDoubleTapRowKey\\]; }' $R \
   && grep -q '((!s.engineWorks && !MSBDNoEngineKeepsRow(key)) || (s.stageManagerEngine && !MSBDStageManagerKeepsRow(key)))' $R \
   && grep -q 'BOOL windowsGroup = sp.cellType == PSGroupCell && \\[sp.identifier isEqualToString:kMSBDWindowsGroupID\\];' $P \
   && grep -q 'if (!hiding || windowsGroup || MSBDNoEngineKeepsRow(MSBDRowRuleKey(\\[sp propertyForKey:@\"key\"\\], sp.identifier))) \\[kept addObject:sp\\];' $P \
   && [ \$(grep -c 'Finder and TextEdit windows still use this setting.' $P) = 1 ] \
   && grep -q 'if (windowsGroup) \\[sp setProperty:@\"Finder and TextEdit windows still use this setting.\" forKey:@\"footerText\"\\];' $P \
   && grep -q 'DMTitleTapAttach(_titleBar, kDMTitleNative);' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'CGRect fill = DMLayoutFrameInArea(@\"fill\", DMNativeDesktop(), \\[UIScreen mainScreen\\].bounds.size);' $W/m07view.x"
check "with no working engine New Windows Open at Fill and Snap Windows to Edges (1.8.6) go too, on the page (their rows; Window Behavior stays) and in the search: every window they size or snap is an engine's (audit 1.8.3 M4)" \
  "grep -q '#define kMSBDNewWindowsFillRowID @\"NEW_WINDOWS_FILL\"' $R && grep -qF 'if (([ident isEqualToString:kMSBDNewWindowsFillRowID] || [ident isEqualToString:kMSBDSnapRowID]) && !s.engineWorks) return YES;' $R \
   && grep -qF 'if ([sp.identifier isEqualToString:kMSBDNewWindowsFillRowID] || [sp.identifier isEqualToString:kMSBDSnapRowID] || [sp.identifier isEqualToString:kMSBDKeepCoveredRowID]) continue;' $P \
   && plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Windows.plist | python3 -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; g=None; r=[]
for x in it:
    g = x.get(\"id\") if x.get(\"cell\")==\"PSGroupCell\" else g
    r += [g] if x.get(\"key\")==\"newWindowsFill\" else []
sys.exit(0 if r==[\"WINDOW_BEHAVIOR_GROUP\"] else 1)'"
check "Group Notifications by App's row (1.8.9.6): the search's state and the Lock Screen page ask the same rule as the hosts (MLNotifGroupsOffered)" \
  "grep -qF 's.lockGroupNotifsOff = !MLNotifGroupsOffered([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);' $ST && grep -qF '#include \"MacLockNotifHostKind.h\"' $R \
   && grep -qF 'if (lock && s.lockGroupNotifsOff && [ident isEqualToString:kMSBDLockGroupNotifsRowID]) return YES;' $R && grep -qF '#define kMSBDLockGroupNotifsRowID @\"MLS_GROUP_NOTIFS\"' $R \
   && grep -qF 'if (!MLNotifGroupsOffered(os)) {' ../statusbar/macstatusbarprefs/MSBMacLockScreenController.m \
   && grep -qF 'if ([sp.identifier isEqualToString:@\"MLS_GROUP_NOTIFS\"]) [specs removeObject:sp];' ../statusbar/macstatusbarprefs/MSBMacLockScreenController.m \
   && grep -qF '[f rangeOfString:@\" Group Notifications by App\"]' ../statusbar/macstatusbarprefs/MSBMacLockScreenController.m"
check "Drag a Corner into a Window (1.8.9.11, 225-R6 / 225e): left out on Stage Manager (which keeps Apple's own corner drag) and when no engine works, reloaded live when windowEngine changes without touching stored cornerDragToWindow" \
  "grep -qF '#define kMSBDCornerGrabRowID @\"CORNER_DRAG_WINDOW\"' $R \
   && grep -qF 'if ([ident isEqualToString:kMSBDCornerGrabRowID] && (!s.engineWorks || s.stageManagerEngine)) return YES;' $R \
   && [ \$(grep -cF 'if ([sp.identifier isEqualToString:kMSBDCornerGrabRowID]) continue;' $P) = 2 ] \
   && grep -A2 'isEqual:@\"windowEngine\"\\] || !\\[value isKindOfClass:\\[NSString class\\]\\]' $P | grep -qF '_specifiers = nil; [self reloadSpecifiers];' \
   && ! grep -q 'CFPreferencesSet.*cornerDragToWindow' $P"
check "Keyboard Button in Status Bar offered across iPadOS 15-18 (common/KeyboardPillRule.h MSBDKeyboardPillOS): pure state field in OwnPageRows.h populated by OwnPageState.h, same rule in Status Bar page, 15 window move gated on MSBDKeyboardPillWindowMoveOS, footer text covers hardware and minimized keyboard" \
  "grep -qF '#include \"KeyboardPillRule.h\"' $R && grep -qF 'if (bar && !s.keyboardPillOS && ([key isEqualToString:kMSBDKeyboardPillKey] || [group isEqualToString:kMSBDKeyboardPillGroupID])) return YES;' $R \
   && grep -qF 's.keyboardPillOS = MSBDKeyboardPillOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);' $ST \
   && grep -qF '#define kMSBDKeyboardPillKey @\"tidyKeyboardPill\"' $R && grep -qF '#define kMSBDKeyboardPillGroupID @\"KEYBOARD_PILL_GROUP\"' $R \
   && grep -qF 'if ([self msb_rootPage] && !MSBDKeyboardPillOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) {' $P \
   && grep -qF 'if ([spec.identifier isEqualToString:kMSBDKeyboardPillGroupID] || [[spec propertyForKey:@\"key\"] isEqual:kMSBDKeyboardPillKey]) [kept removeObject:spec];' $P \
   && grep -qF 'MSBDKeyboardPillWindowMoveOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)' ../statusbar/MSBDWindowCore.x \
   && plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -I -c 'import json,sys; it=json.load(sys.stdin)[\"items\"]; g=[x for x in it if x.get(\"label\")==\"Keyboard\"]; r=[x for x in it if x.get(\"key\")==\"tidyKeyboardPill\"]; sys.exit(0 if len(g)==1 and g[0].get(\"id\")==\"KEYBOARD_PILL_GROUP\" and g[0].get(\"footerText\")==\"With a hardware keyboard or a minimized keyboard, the keyboard and dictation buttons iPadOS shows at the bottom of the screen move into the status bar.\" and len(r)==1 else 1)'"
check "Keyboard Button in Status Bar on by default across iPadOS 15-18 (Root.plist default and MSBDCoreInit.x); untouched updates get it on, stored OFF choices stay respected (no OldDefaults @NO freeze)" \
  "! awk '/^static NSArray<NSArray \\*> \\*OldDefaults\\(void\\) \\{/,/^}/' ../macsettings/sshtoggled/main.m | grep -qF '@[@\"com.besiktasliseba.macstatusbar\", @\"tidyKeyboardPill\", @NO,' \
   && plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -I -c 'import json,sys; r=[x for x in json.load(sys.stdin)[\"items\"] if x.get(\"key\")==\"tidyKeyboardPill\"]; sys.exit(0 if len(r)==1 and r[0].get(\"default\") is True else 1)' \
   && grep -qF 'static inline bool MSBDKeyboardPillOS(long major) { return major >= 15 && major <= 18; }' ../common/KeyboardPillRule.h \
   && grep -qF 'static inline bool MSBDKeyboardPillOn(bool stored, long major) { return MSBDKeyboardPillOS(major) && stored; }' ../common/KeyboardPillRule.h"
[ $fails = 0 ] && echo "test-ownpagerows: wiring checks pass" || { echo "test-ownpagerows: wiring checks FAILED"; exit 1; }
