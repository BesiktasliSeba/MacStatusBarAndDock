#!/bin/bash
# test-showresizehandles.sh -- Headless Mac C11 logic, ASan/UBSan, Mac Catalyst UIKit (release & DEBUG), plist/site wiring, and
# made-to-fail mutation tests for Settings > Windows & Multitasking > Show Resize Handles (1.8.9.5).
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"; cp "$W/m08view.x" "$W/m02/MSBDStageManager.x"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)

R0=../common/ShowResizeHandlesRule.h
awk '/^\/\/ ==== SECTION: ShowResizeHandles\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: ShowResizeHandles\.h ====$/{exit} f{print}' "$W/m07view.x" > "$W/ShowResizeHandles.h"
H0="$W/ShowResizeHandles.h"
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb "$W/m02" "$W/sb-m08/StatusBar.x"
{ awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} f{print}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"
{ cat "$W/StatusBar-m09.x"; awk '/^\/\/ ==== SECTION: /{s=1} !s{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/StatusBar+M07.x"
X0="$W/StatusBar+M07.x"
PL0=../statusbar/macstatusbarprefs/Resources/Windows.plist
RHP0=../statusbar/macstatusbarprefs/Resources/ResizeHandles.plist
RC0=../statusbar/macstatusbarprefs/MSBRootListController.m
OP0=../common/OwnPageRows.h
SR0=../common/SettingsRoot.h
TI0=../common/TweakIndex.h
WF0=../statusbar/WindowFront.h
CM0=crashmap-rules.txt

cutfn() { awk -v s="$2" '!f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }
meth() { awk -v b="$2" -v s="$3" 'index($0, b) == 1 {inb=1} inb && !f && index($0, s) == 1 {f=1} f {print; n += gsub(/\{/, "{"); n -= gsub(/\}/, "}"); if (n <= 0) exit}' "$1"; }

LINES=('static const CGFloat kSMCornerR = 10.0;'
       'static BOOL gTintGrips = YES;'
       'static BOOL gSMAppleHandles = NO;'
       'static const CGFloat kResizeGripLength = 13.0, kResizeGripThickness = 2.5;'
       'static const void *kZetsuGripLKey = &kZetsuGripLKey, *kZetsuGripRKey = &kZetsuGripRKey;'
       'static const void *kMWGripKey = &kMWGripKey;'
       'static const void *kStageGripBLKey = &kStageGripBLKey;'
       'static const void *kStageGripBRKey = &kStageGripBRKey;'
       'static const void *kA5ChromeKey = &kA5ChromeKey, *kA5GripBLKey = &kA5GripBLKey,'
       'static NSHashTable *gSMCards;'
       'static char kSMGripLKey, kSMGripRKey;'
       'static char kSMGrabberTintKey;'
       'static char kSMGrabberAppleAlphaKey;'
       'static int gSMGrabberOwnAlpha = 0;')
FNS=('static UIView *DMMakeResizeGrip(void) {'
     'static UIColor *DMResizeGripColor(BOOL dark) {'
     'static void DMSMPlaceGrips(UIView *card, NSString *bundle, BOOL show) {'
     'static void DMSMChromeOnTop(UIView *card, UIView *bar) {'
     'static NSArray<UIView *> *DMWindowedGripsOf(UIView *w) {'
     'static void DMWindowedGripsFollow(void) {'
     'static void DMSMGrabberAlphaOurs(UIView *g, CGFloat a) {'
     'static void DMSMReapplyGrabbers(UIView *card) {')
HOOK='%hook SBAppResizeGrabberView'

run_suite() {   # $1 rule.h, $2 sb.h, $3 StatusBar.x, $4 workdir, $5 quiet
    local R=$1 H=$2 X=$3 d=$4 q=$5 h out rc=0
    mkdir -p "$d/common" "$d/statusbar"
    cp "$R" "$d/common/ShowResizeHandlesRule.h" || return 99
    cp "$H" "$d/statusbar/ShowResizeHandles.h" || return 99

    # 1. Pure C11 (-O2) + ASan/UBSan
    xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -I"$d" -o "$d/tc" test-showresizehandles.c 2>"$d/cc_c.txt" || { [ -n "$q" ] || cat "$d/cc_c.txt"; return 99; }
    out=$("$d/tc"); [ $? -eq 0 ] || rc=$((rc + 1))
    [ -n "$q" ] || echo "$out"

    if [ -z "$q" ]; then
        xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d" -o "$d/tc_san" test-showresizehandles.c || return 99
        out=$("$d/tc_san"); [ $? -eq 0 ] || rc=$((rc + 1))
        echo "$out (ASan/UBSan)"
    fi

    # 2. Slice StatusBar.x and build/run Mac Catalyst UIKit suite (release + DEBUG)
    for h in "${LINES[@]}"; do [ -n "$(line "$X" "$h")" ] || { [ -n "$q" ] || echo "FAIL  missing line: $h"; return 99; }; done
    for h in "${FNS[@]}"; do [ -n "$(cutfn "$X" "$h")" ] || { [ -n "$q" ] || echo "FAIL  missing fn: $h"; return 99; }; done
    {
        for h in "${LINES[@]}"; do line "$X" "$h"; done
        for h in "${FNS[@]}"; do cutfn "$X" "$h"; done
        echo '@implementation SBAppResizeGrabberView'
        meth "$X" "$HOOK" '- (void)setAlpha:(CGFloat)a {' | perl -pe 's/^(\s*)%orig\((.*)\);$/$1\[super setAlpha:($2)\];/'
        meth "$X" "$HOOK" '- (void)layoutSubviews {' | perl -pe 's/^(\s*)%orig;$/$1\[super layoutSubviews\];/'
        echo '@end'
    } > "$d/srh-real.inc"
    /usr/bin/grep -q '%orig' "$d/srh-real.inc" && return 99

    for dbg in 0 1; do
        xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
            -DDEBUG=$dbg -fobjc-arc -Wall -Wextra -Wno-unused-function -Wno-unused-variable -Werror -I"$d" \
            -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$d/tm$dbg" test-showresizehandles.m 2>"$d/cc_m$dbg.txt" \
            || { [ -n "$q" ] || cat "$d/cc_m$dbg.txt"; return 99; }
        out=$("$d/tm$dbg"); [ $? -eq 0 ] || rc=$((rc + 1))
        [ -n "$q" ] || echo "$out (DEBUG=$dbg)"
    done

    # 3. Site checks on StatusBar.x
    if cutfn "$X" 'static void DMLightGroupsRefresh(void) {' | /usr/bin/grep -qF 'if (DMShowResizeHandlesTickNeeded()) DMShowResizeHandlesFollow();' \
       && cutfn "$X" 'static void DMSyncWindowsForLibraryBody(void) {' | /usr/bin/grep -qF 'if (DMShowResizeHandlesTickNeeded()) DM_PERF("handles", DMShowResizeHandlesFollow());' \
       && cutfn "$X" 'static void DMLoadPrefs(void) {' | /usr/bin/grep -qF 'DMShowResizeHandlesLoadPref();' \
       && cutfn "$X" 'void DMSMRefreshBars(void) {' | /usr/bin/grep -qF 'DMShowResizeHandlesSyncSMCards();' \
       && cutfn "$X" 'static void DMStyleStage(UIView *stage) {' | /usr/bin/grep -qF '!DMShowResizeHandlesForStage(stage)' \
       && cutfn "$X" 'static void DMAerial5Theme(UIView *stage) {' | /usr/bin/grep -qF 'DMShowResizeHandlesForStage(stage)' \
       && cutfn "$X" 'static void DMZetsuMacShape(UIWindow *w, UIView *menu, UIView *toolbar) {' | /usr/bin/grep -qF 'DMShowResizeHandlesForStage(w)' \
       && cutfn "$X" 'static void DMRestyleWindowButtons(AXWindowView *w) {' | /usr/bin/grep -qF '!DMShowResizeHandlesForStage(w)' \
       && /usr/bin/grep -qF 'gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;' "$X" \
       && /usr/bin/grep -qx '// ==== SECTION: ShowResizeHandles.h ====' "$W/m07view.x"; then
        [ -n "$q" ] || echo "PASS  StatusBar.x: all engines, DMLoadPrefs, DMLightGroupsRefresh, DMSMRefreshBars, and watcher wired"
    else
        [ -n "$q" ] || echo "FAIL  StatusBar.x: missing Show Resize Handles site wiring"
        rc=$((rc + 1))
    fi

    return $rc
}

run_suite "$R0" "$H0" "$X0" "$W/real" ""
rc=$?

# 4. Plist, OwnPageRows, SettingsRoot, WindowFront, and crashmap-rules checks
check() {
    if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
}

check_subpage_structure() {   # $1 Windows.plist, $2 ResizeHandles.plist
    python3 -I - "$1" "$2" <<'PY'
import plistlib, sys
win = plistlib.load(open(sys.argv[1], "rb"))
rh = plistlib.load(open(sys.argv[2], "rb"))
wit = win["items"]
# 1. Windows.plist: zero direct handle setting rows and zero handle footer lines left on Windows.plist;
#    exactly one Resize Handles PSLinkCell in WINDOWS_GROUP right after windowsBehindApps.
handle_keys = {"resizeHandleStyle", "showResizeHandles", "tintResizeHandles"}
if any(x.get("key") in handle_keys for x in wit):
    sys.exit(1)
wids = [x.get("id") or x.get("key") for x in wit]
if wids.count("RESIZE_HANDLES_PAGE") != 1:
    sys.exit(2)
idx = wids.index("RESIZE_HANDLES_PAGE")
link = wit[idx]
wgrp = [x for x in wit[:idx] if x.get("cell") == "PSGroupCell"][-1]
if not (
    wgrp.get("id") == "WINDOWS_GROUP"
    and wgrp.get("stockHides") is True
    and not (wgrp.get("footerText") or "")
    and wids[idx - 1] == "windowsBehindApps"
    and link.get("cell") == "PSLinkCell"
    and link.get("detail") == "MSBResizeHandlesListController"
    and link.get("label") == "Resize Handles"
    and "key" not in link
):
    sys.exit(3)

# 2. ResizeHandles.plist: title "Resize Handles", one group RESIZE_HANDLES_GROUP (stockHides, public-rules footer),
#    and the three rows in exact order: resizeHandleStyle -> showResizeHandles -> tintResizeHandles.
if rh.get("title") != "Resize Handles":
    sys.exit(4)
rit = rh["items"]
grps = [x for x in rit if x.get("cell") == "PSGroupCell"]
rows = [x for x in rit if x.get("cell") != "PSGroupCell"]
if len(grps) != 1 or len(rows) != 3 or rit[0] is not grps[0]:
    sys.exit(5)
g = grps[0]
footer = g.get("footerText") or ""
if not (
    g.get("id") == "RESIZE_HANDLES_GROUP"
    and g.get("stockHides") is True
    and "corners" in footer
    and "\u2014" not in footer
    and " we " not in f" {footer.lower()} "
):
    sys.exit(6)

r_style, r_show, r_tint = rows
ok = (
    [x.get("key") for x in rows] == ["resizeHandleStyle", "showResizeHandles", "tintResizeHandles"]
    and r_style.get("id") == "RESIZE_HANDLE_STYLE"
    and r_style.get("label") == "Handle Style"
    and r_style.get("cell") == "PSLinkListCell"
    and r_style.get("detail") == "PSListItemsController"
    and r_style.get("default") == "ours"
    and r_style.get("defaults") == "com.besiktasliseba.macstatusbar"
    and r_style.get("PostNotification") == "com.besiktasliseba.macstatusbar/prefsChanged"
    and r_style.get("validValues") == ["ours", "stagemanager"]
    and r_style.get("validTitles") == ["Mac", "Stage Manager"]
    and r_show.get("id") == "SHOW_RESIZE_HANDLES"
    and r_show.get("label") == "Show Resize Handles"
    and r_show.get("cell") == "PSLinkListCell"
    and r_show.get("detail") == "PSListItemsController"
    and r_show.get("default") == "always"
    and r_show.get("defaults") == "com.besiktasliseba.macstatusbar"
    and r_show.get("PostNotification") == "com.besiktasliseba.macstatusbar/prefsChanged"
    and r_show.get("validValues") == ["always", "front", "never"]
    and r_show.get("validTitles") == ["Always", "Front Window Only", "Never"]
    and "corners" in (r_show.get("staticTextMessage") or "")
    and "\u2014" not in (r_show.get("staticTextMessage") or "")
    and r_tint.get("id") == "TINT_RESIZE_HANDLES"
    and r_tint.get("label") == "Tint Resize Handles"
    and r_tint.get("cell") == "PSSwitchCell"
    and r_tint.get("default") is False
    and r_tint.get("defaults") == "com.besiktasliseba.macstatusbar"
    and r_tint.get("PostNotification") == "com.besiktasliseba.macstatusbar/prefsChanged"
)
sys.exit(0 if ok else 7)
PY
}

check_subpage_search() {   # $1 Windows.plist, $2 ResizeHandles.plist, $3 OwnPageRows.h, $4 SettingsRoot.h, $5 workdir
    local wp=$1 rhp=$2 op=$3 sr=$4 d=$5
    mkdir -p "$d/bundle" "$d/inc"
    cp "$wp" "$d/bundle/Windows.plist" || return 99
    cp "$rhp" "$d/bundle/ResizeHandles.plist" || return 99
    cp "$op" "$d/inc/OwnPageRows.h" || return 99
    cp "$sr" "$d/inc/SettingsRoot.h" && cp ../common/DisplayPresent.h "$d/inc/" || return 99
    cat > "$d/tidx.m" <<'OBJC'
#import <Foundation/Foundation.h>
#import "TweakIndex.h"
#import "OwnPageRows.h"
#import "SettingsRoot.h"
int main(int argc, char **argv) {
    (void)argc;
    @autoreleasepool {
        NSString *bundle = @(argv[1]);
        MTIConfig *c = [MTIConfig new];
        c.plDirs = @[]; c.bundleDirs = @[]; c.supportDir = @"/nonexistent";
        c.languages = @[@"en-US"]; c.cfVersion = 1953.1; c.maxPerPane = 400; c.maxTotal = 6000;
        c.own = @[@{@"id": @"MAC_WINDOWS", @"title": @"Windows & Multitasking", @"bundle": bundle, @"plist": @"Windows"}];
        NSArray<MTIEntry *> *all = MTIBuild(c);
        MTIEntry *(^findTitle)(NSString *) = ^MTIEntry *(NSString *t) {
            for (MTIEntry *e in all) if ([e.title isEqualToString:t]) return e;
            return nil;
        };
        MTIEntry *page = findTitle(@"Resize Handles");
        MTIEntry *style = findTitle(@"Handle Style");
        MTIEntry *show = findTitle(@"Show Resize Handles");
        MTIEntry *tint = findTitle(@"Tint Resize Handles");
        if (!page || !style || !show || !tint) return 1;
        if (!(page.depth == 2 && page.opensPage && [MTIPrefsURL(page.uid) isEqualToString:@"prefs:root=MAC_WINDOWS&path=RESIZE_HANDLES_PAGE"])) return 2;
        NSArray<NSArray *> *triples = @[
            @[style, @"RESIZE_HANDLE_STYLE", @"resizeHandleStyle", @"handle style"],
            @[show,  @"SHOW_RESIZE_HANDLES", @"showResizeHandles", @"show resize handles"],
            @[tint,  @"TINT_RESIZE_HANDLES", @"tintResizeHandles", @"tint resize handles"],
        ];
        for (NSArray *tr in triples) {
            MTIEntry *e = tr[0]; NSString *rid = tr[1], *key = tr[2], *q = tr[3];
            NSString *want15 = [NSString stringWithFormat:@"prefs:root=MAC_WINDOWS&path=RESIZE_HANDLES_PAGE#%@", rid];
            NSString *want18 = [NSString stringWithFormat:@"prefs:root=General&path=MAC_WINDOWS/RESIZE_HANDLES_PAGE#%@", rid];
            if (!(e.depth == 3 && !e.opensPage && e.stockHides && [e.key isEqualToString:key]
                  && [e.crumb isEqualToString:@"Windows & Multitasking → Resize Handles"]
                  && [e.path isEqualToArray:@[@"RESIZE_HANDLES_PAGE", rid]]
                  && [MTIPrefsURL(e.uid) isEqualToString:want15]
                  && [MSBDSettingsLinkForRoot(MTIPrefsURL(e.uid), YES) isEqualToString:want18])) return 3;
            if (![MTIMatch(all, q, 20) containsObject:e]) return 4;
        }
        // Visibility across engine states:
        MSBDOwnPages aerial = {0}; aerial.barLine = aerial.engineWorks = YES;
        NSArray *shownAerial = MSBDOwnRowsShown(all, aerial);
        if (!([shownAerial containsObject:page] && ![shownAerial containsObject:style] && [shownAerial containsObject:show] && [shownAerial containsObject:tint])) return 5;
        MSBDOwnPages sm = aerial; sm.stageManagerEngine = YES;
        NSArray *shownSM = MSBDOwnRowsShown(all, sm);
        if (!([shownSM containsObject:page] && [shownSM containsObject:style] && [shownSM containsObject:show] && [shownSM containsObject:tint])) return 6;
        MSBDOwnPages noEng = aerial; noEng.engineWorks = NO;
        NSArray *shownNoEng = MSBDOwnRowsShown(all, noEng);
        if ([shownNoEng containsObject:page] || [shownNoEng containsObject:style] || [shownNoEng containsObject:show] || [shownNoEng containsObject:tint]) return 7;
        return 0;
    }
}
OBJC
    xcrun clang -fobjc-arc -Wall -Wno-unused-function -I"$d/inc" -I../common -framework Foundation -o "$d/tidx" "$d/tidx.m" 2>"$d/cc_tidx.txt" || { cat "$d/cc_tidx.txt"; return 99; }
    "$d/tidx" "$d/bundle"
}

check "Windows.plist + ResizeHandles.plist: single Resize Handles link row in WINDOWS_GROUP -> sub-page with Handle Style, Show Resize Handles, Tint Resize Handles in order" \
  "check_subpage_structure '$PL0' '$RHP0'"

check "Settings search (TweakIndex.h + OwnPageRows.h + SettingsRoot.h): finds all 3 rows, lands on ResizeHandles.plist (15-17 & 18), obeys engine/bar visibility" \
  "check_subpage_search '$PL0' '$RHP0' '$OP0' '$SR0' '$W/idxreal'"

check "MSBRootListController.m, OwnPageRows.h, SettingsRoot.h, WindowFront.h, and crashmap-rules.txt wired cleanly" \
  "/usr/bin/grep -qF '#define kMSBDResizeHandlesPageRowID @\"RESIZE_HANDLES_PAGE\"' '$OP0' \
   && /usr/bin/grep -qF '#define kMSBDShowResizeHandlesKey @\"showResizeHandles\"' '$OP0' \
   && /usr/bin/grep -qF 'if (!s.engineWorks && MSBDHandlesRow(key)) return YES;' '$OP0' \
   && /usr/bin/grep -q '^@interface MSBResizeHandlesListController : MSBRootListController\$' '$RC0' \
   && /usr/bin/grep -q '^- (NSString \\*)msb_plistName { return @\"ResizeHandles\"; }\$' '$RC0' \
   && /usr/bin/grep -q '^- (BOOL)msb_rootPage { return NO; }\$' '$RC0' \
   && /usr/bin/grep -qF 'if ([self msb_resizeHandlesPage]) _specifiers = [self msb_windowsPageNotes:_specifiers];' '$RC0' \
   && /usr/bin/grep -qF '@\"RESIZE_HANDLES_PAGE\"' '$SR0' \
   && /usr/bin/grep -qF '@\"SHOW_RESIZE_HANDLES\"' '$SR0' \
   && /usr/bin/grep -qF '@\"Show Resize Handles\"' '$SR0' \
   && /usr/bin/grep -qF 'if (DMShowResizeHandlesTickNeeded()) DMShowResizeHandlesFollow();' '$WF0' \
   && /usr/bin/grep -qF 'target showResizeHandles pref com.besiktasliseba.macstatusbar showResizeHandles 0 0 offtext=always Show Resize Handles|Show Resize Handles' '$CM0' \
   && /usr/bin/grep -qF 'sym MacStatusBarCore ^_*(DMShowResizeHandles|MSBDShowHandles|MSBDGrabber)[A-Z] showResizeHandles' '$CM0' \
   && /usr/bin/grep -qF 'file MacStatusBarCore ^ShowResizeHandles(Rule)?\.h\$ showResizeHandles' '$CM0'"

# 5. Made-to-fail copies (each breaks one contract and must fail with 1..98, not compile failure 99)
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {   # $1 what, $2 which (rule|sb|x), $3 perl expr
    local d="$W/m$((++k))" r="$R0" h="$H0" x="$X0" target out_file n
    mkdir -p "$d"
    if [ "$2" = "rule" ]; then target="$R0"; out_file="$d/rule.h"; r="$out_file"
    elif [ "$2" = "sb" ]; then target="$H0"; out_file="$d/sb.h"; h="$out_file"
    else target="$X0"; out_file="$d/StatusBar.x"; x="$out_file"; fi
    perl -0777 -pe "$3" "$target" > "$out_file"
    if cmp -s "$out_file" "$target"; then echo "FAIL  made-to-fail unchanged: $1"; rc=1; return; fi
    run_suite "$r" "$h" "$x" "$d/w" "q"; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then
        echo "PASS  caught: $1 ($n suite(s) failed)"
    else
        echo "FAIL  not caught (exit $n): $1"
        rc=1
    fi
}

mtf "default falls back to Never instead of Always" rule 's/if \(!s \|\| !\*s\) return kMSBDShowHandlesAlways;/if (!s || !*s) return kMSBDShowHandlesNever;/'
mtf "Front Window Only shows handles on back windows too" rule 's/case kMSBDShowHandlesFrontOnly: return isFrontOnItsDesktop;/case kMSBDShowHandlesFrontOnly: (void)isFrontOnItsDesktop; return true;/'
mtf "Never still shows handles on front window" rule 's/case kMSBDShowHandlesNever:     return false;/case kMSBDShowHandlesNever:     return isFrontOnItsDesktop;/'
mtf "Always runs watcher tick at rest when clean" rule 's/return effectiveMode != kMSBDShowHandlesAlways \|\| dirty;/(void)effectiveMode; (void)dirty; return true;/'
mtf "no working engine fails to fall back to Always" rule 's/if \(!engineWorks\) return kMSBDShowHandlesAlways;/(void)engineWorks;/'
mtf "Aerial 5 hides the DMA5GripBox touch box instead of only the visual grip mark" sb 's/if \(in\.hidden == vis\) \{ in\.hidden = !vis; wChanged = YES; \}/if (box.hidden == vis) { box.hidden = !vis; wChanged = YES; }/'
mtf "MilkyWay4 hides sizeChanger touch box instead of only the grip mark" sb 's/if \(gm\.hidden == vis\) \{ gm\.hidden = !vis; wChanged = YES; \}/if (sc.hidden == vis) { sc.hidden = !vis; wChanged = YES; }/'
mtf "Keep Covered Windows in Front ignored by front-stage resolver" sb 's/DMWindowPinActiveStage\(DMKeepCoveredActive\(rawTop\)\)/DMWindowPinActiveStage(rawTop)/'
mtf "Stage Manager Front Window Only compares cardBundle instead of cardKey (breaks 2 windows of same app)" sb 's/NSString \*ck = DMSMCardKey\(card\) \?: DMSMCardBundle\(card\);/NSString *ck = DMSMCardBundle(card);/'
mtf "Stage Manager dual-display ignores external TV front window" sb 's/int way = DMBarFrontOn\(tv, &app, &deskKey, &noLights, &native\);/int way = kMSBDBarFrontNone;/'
mtf "Stage Manager SBAppResizeGrabberView -setAlpha: ignores gDMShowHandlesSMCardFn" x 's/BOOL hide = DMSMEngine\(\) && \(!gSMAppleHandles \|\| \(gDMShowHandlesSMCardFn && !gDMShowHandlesSMCardFn\(DMSMCardOfView\(\(UIView \*\)self\)\)\)\);/BOOL hide = DMSMEngine() \&\& !gSMAppleHandles;/'
mtf "StatusBar.x watcher drops DMShowResizeHandlesFollow" x 's/\n    if \(DMShowResizeHandlesTickNeeded\(\)\) DM_PERF\("handles", DMShowResizeHandlesFollow\(\)\);[^\n]*//'

mtf_page() {   # $1 what, $2 cmd using $MTF_D
    local d="$W/mp$((++k))" n
    mkdir -p "$d"
    MTF_D="$d" eval "$2"; n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then
        echo "PASS  caught: $1 (exit $n)"
    else
        echo "FAIL  not caught (exit $n): $1"
        rc=1
    fi
}

mtf_page "handle row left directly on Windows.plist alongside sub-page link" \
  'python3 -I -c "import os,plistlib; d=plistlib.load(open(\"$PL0\",\"rb\")); d[\"items\"].append({\"cell\":\"PSSwitchCell\",\"key\":\"tintResizeHandles\",\"label\":\"Tint Resize Handles\"}); plistlib.dump(d,open(os.environ[\"MTF_D\"]+\"/Windows.plist\",\"wb\"))" || exit 99; check_subpage_structure "$MTF_D/Windows.plist" "$RHP0"'

mtf_page "wrong row order on ResizeHandles.plist (Tint before Show)" \
  'python3 -I -c "import os,plistlib; d=plistlib.load(open(\"$RHP0\",\"rb\")); d[\"items\"][2],d[\"items\"][3]=d[\"items\"][3],d[\"items\"][2]; plistlib.dump(d,open(os.environ[\"MTF_D\"]+\"/ResizeHandles.plist\",\"wb\"))" || exit 99; check_subpage_structure "$PL0" "$MTF_D/ResizeHandles.plist"'

mtf_page "handle footer text left on WINDOWS_GROUP on Windows.plist" \
  'python3 -I -c "import os,plistlib; d=plistlib.load(open(\"$PL0\",\"rb\")); [x for x in d[\"items\"] if x.get(\"id\")==\"WINDOWS_GROUP\"][0][\"footerText\"]=\"Old handle note\"; plistlib.dump(d,open(os.environ[\"MTF_D\"]+\"/Windows.plist\",\"wb\"))" || exit 99; check_subpage_structure "$MTF_D/Windows.plist" "$RHP0"'

mtf_page "broken sub-page link detail breaks Settings search depth-3 landing on ResizeHandles.plist" \
  'python3 -I -c "import os,plistlib; d=plistlib.load(open(\"$PL0\",\"rb\")); [x for x in d[\"items\"] if x.get(\"id\")==\"RESIZE_HANDLES_PAGE\"][0][\"label\"]=\"Other\"; [x for x in d[\"items\"] if x.get(\"id\")==\"RESIZE_HANDLES_PAGE\"][0][\"detail\"]=\"MSBUnknownController\"; plistlib.dump(d,open(os.environ[\"MTF_D\"]+\"/Windows.plist\",\"wb\"))" || exit 99; check_subpage_search "$MTF_D/Windows.plist" "$RHP0" "$OP0" "$SR0" "$MTF_D/idx"'

mtf_page "OwnPageRows.h leaks ResizeHandles.plist rows into search when no engine works" \
  'python3 -I -c "import os; s=open(\"$OP0\").read(); t=s.replace(\"if (!s.engineWorks && MSBDHandlesRow(key)) return YES;\",\"\",1); assert s!=t; open(os.environ[\"MTF_D\"]+\"/OwnPageRows.h\",\"w\").write(t)" || exit 99; check_subpage_search "$PL0" "$RHP0" "$MTF_D/OwnPageRows.h" "$SR0" "$MTF_D/idx"'

exit $rc
