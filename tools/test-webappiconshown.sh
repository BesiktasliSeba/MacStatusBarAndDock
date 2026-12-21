#!/bin/bash
# FEATURE: webapps
# Mac test of 291e + 291f (1.9.0 Web Apps, from the candidate's device rows):
#  NF-1  once the root tool has registered a web app with its new icon it tells SpringBoard (kMSBDWebAppIconShownName), and SpringBoard reloads
#        that app's picture itself: iPadOS 15.6.1 kept the Dock's old picture until a respring. The reload (MSBDWebAppDock.m WDShowNewIcon) is
#        cut out of the real file and run here on the Mac (Mac Catalyst UIKit) with stand-ins of SpringBoard's icons, icon views and icon model
#        (test-webappiconshown.m); the tool's note itself is run for real in test-webapptool.sh.
#        291f: the note's handling (WDIconShown) is run too: IconServices' cached pictures of the app dropped first, off the main thread
#        (_ISInvalidateCacheEntriesForBundleIdentifier, a stand-in here), then three passes; after kWDClearWait without it; never twice; only
#        the record's apps. In the test's copy only, its waits run 50 times faster and the dlsym of the clear is the test's own lookup.
#  NF-2b Settings' Open waits for the web app in front (SpringBoard's kMSBDWebAppFrontName), not for the open request's own NO.
#  NF-4  Delete Web App drops a new icon's pending mark before it ends the app, so SpringBoard's exit callback asks nothing.
# Then the wiring (test-webappiconshown.py) and made-to-fail copies of each file, each of which must be caught.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
WD=../statusbar/MSBDWebAppDock.m; TM=../webapps/helper/main.m; CI=../statusbar/MSBDCoreInit.x; ST=../statusbar/macstatusbarprefs/MSBWebAppsController.m; RH=../common/WebAppRecord.h
fn() {   # $1 file, $2 first line: one function, by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
build() {   # $1 MSBDWebAppDock.m, $2 dir, $3 quiet: the test built on that code; 99 = the code was not found
  local X=$1 d=$2
  mkdir -p "$d"
  { fn "$X" 'static BOOL WDVoidCall(id o, SEL s) {'
    fn "$X" 'static void WDDockIconViews(UIView *v, NSString *bundleID, NSMutableArray *icons, NSMutableSet<NSValue *> *lists, int depth, int *budget) {'
    fn "$X" 'static void WDLabelViews(UIView *v, NSString *bundleID, NSMutableArray<UIView *> *out, int depth, int *budget) {'
    fn "$X" 'static NSUInteger WDLabelsAgain(NSString *bundleID) {'
    grep -E '^typedef struct \{ CGSize size; CGFloat scale; CGFloat continuousCornerRadius; \} WDSBInfo;' "$X"
    fn "$X" 'static BOOL WDSBHas(id o, const char *sel, const char *types) {'
    grep -E '^static id WDSBGet\(id o, const char \*sel\) \{.*\}$' "$X"
    for f in 'static void WDSBSize(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, CGFloat w, CGFloat h, CGFloat s) {' \
             'static void WDSBTake(NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *sizes, id o, CGFloat screen) {' \
             'static NSDictionary<NSString *, NSArray<NSNumber *> *> *WDSBSizes(id icon, NSString *bundleID) {' \
             'static NSInteger WDSnowBoardForget(id icon, NSString *bundleID, NSUInteger *asked, BOOL *stock) {'; do fn "$X" "$f"; done   # (331: no SnowBoard here: test-webappsnowboard)
    fn "$X" 'static void WDShowNewIcon(NSString *bundleID, int pass) {'
    grep -E '^static const double kWDClearWait = |^typedef void \(\*WDISClearFn\)\(NSString \*\);$' "$X"
    fn "$X" 'static WDISClearFn WDISClear(void) {'
    fn "$X" 'static void WDIconShown(NSString *appID) {'; } \
    | sed -e 's/dlsym(RTLD_DEFAULT, "_ISInvalidateCacheEntriesForBundleIdentifier")/TestClearLookup()/' -e 's/\* NSEC_PER_SEC)/* NSEC_PER_SEC \/ 50)/g' \
        -e 's/dispatch_once(&once, ^{ fn = (WDISClearFn)TestClearLookup(); });/fn = (WDISClearFn)TestClearLookup(); (void)once;/' > "$d/one-shown.inc"
  [ "$(grep -c -E '^static (BOOL WDVoidCall|void WDDockIconViews|void WDLabelViews|NSUInteger WDLabelsAgain|void WDShowNewIcon|const double kWDClearWait|WDISClearFn WDISClear|void WDIconShown)\b' "$d/one-shown.inc")" = 8 ] \
    && grep -q 'TestClearLookup()' "$d/one-shown.inc" || { echo "FAIL  the code was not found in $X"; return 99; }
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -framework Foundation -o "$d/t" test-webappiconshown.m 2> "$d/cc.txt" || { [ -n "$3" ] || cat "$d/cc.txt"; echo "FAIL  the real code did not build"; return 1; }
  [ -s "$d/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$d/cc.txt"; return 1; }
  return 0
}
fails=0
build "$WD" "$W/real" || exit 1
"$W/real/t" || fails=1
python3 -I test-webappiconshown.py "$TM" "$WD" "$CI" "$ST" "$RH" || fails=1

# made-to-fail: the run (a copy of MSBDWebAppDock.m whose reload misses one part)
mtfrun() {   # $1 name, $2 filter on MSBDWebAppDock.m
  "$2" < "$WD" > "$W/wd.m"
  if cmp -s "$W/wd.m" "$WD"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  rm -rf "$W/m"
  if build "$W/wd.m" "$W/m" quiet && "$W/m/t" > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
nodock() { sed 's/    for (UIView \*w in WDDockWindows()) WDDockIconViews(w, bundleID, icons, lists, 0, \&budget);//'; }
nodedupe() { sed 's/if (\[icons indexOfObjectIdenticalTo:icon\] == NSNotFound) \[icons addObject:icon\];/[icons addObject:icon];/'; }
noapp() { sed 's/if (\[b isKindOfClass:\[NSString class\]\] \&\& \[b isEqualToString:bundleID\]) {/if (1) {/'; }
nolayout() { sed 's/\[list setNeedsLayout\]; \[list.superview setNeedsLayout\];//'; }
noshape() { sed 's/if (!t || strcmp(t, "v16@0:8")) return NO;/if (!t) return NO;/'; }
mtfrun "only the icon model's icon reloaded, not the Dock's own icons" nodock
mtfrun "an icon in two views reloaded twice" nodedupe
mtfrun "every app's icon in the Dock reloaded" noapp
mtfrun "the Dock's lists not laid out again" nolayout
mtfrun "a -reloadIconImage of another shape called" noshape
# 291f: the note's handling
passesfirst() { awk '{ print } /^    if \(!clear\) \{ passes\(@"not dropped \(no per-app clear in this IconServices\)"\); return; \}$/ { print "    passes(@\"early\");" }'; }
clearonmain() { awk '/^static void WDIconShown\(NSString \*appID\) \{$/ { f = 1 } f && /dispatch_async\(dispatch_get_global_queue\(QOS_CLASS_USER_INITIATED, 0\), \^\{/ { sub(/dispatch_get_global_queue\(QOS_CLASS_USER_INITIATED, 0\)/, "dispatch_get_main_queue()"); f = 0 } { print }'; }
nowaitout() { sed 's/passes(\[NSString stringWithFormat:@"not dropped within %.0f s (shown without it)", kWDClearWait\]);/;/'; }
twice() { sed 's/^        if (started) return;$//'; }
twopasses() { sed 's/for (int pass = 0; pass < 3; pass++)/for (int pass = 0; pass < 2; pass++)/'; }
anyapp() { sed 's/^    if (!MSBDWebAppIDIsOurs(appID)) return;$//'; }
mtfrun "the reload passes start before IconServices' clear returned" passesfirst
mtfrun "IconServices' clear on the main thread" clearonmain
mtfrun "a clear that does not return holds the passes back for good" nowaitout
mtfrun "the passes run twice when the clear returns after the wait" twice
mtfrun "only two passes" twopasses
mtfrun "IconServices' clear for an app that is not one of the record's" anyapp
# 307: the label pass and the name check
labelany() { sed 's/if (\[b isKindOfClass:\[NSString class\]\] \&\& \[b isEqualToString:bundleID\]) \[out addObject:v\];/[out addObject:v];/'; }
labelnobudget() { sed 's/if (!v || depth > 24 || --(\*budget) < 0) return;/if (!v || depth > 24) return;/'; }
nonamecheck() { sed 's/^                if (pass == 2) MSBDWebAppHomeNameCheck(appID, 0);.*$//'; }
namecheckearly() { sed 's/if (pass == 2) MSBDWebAppHomeNameCheck(appID, 0);/if (pass == 0) MSBDWebAppHomeNameCheck(appID, 0);/'; }
mtfrun "307: the label pass takes every app's icon views" labelany
mtfrun "307: the label pass walks without its budget" labelnobudget
mtfrun "307: no name check after the passes" nonamecheck
mtfrun "307: the name check after the first pass, not the last" namecheckearly

# made-to-fail: the wiring (a copy of one file)
mtf() {   # $1 name, $2 the file, $3 a filter on it
  "$3" < "$2" > "$W/copy"
  if cmp -s "$W/copy" "$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  local a=$TM b=$WD c=$CI d=$ST e=$RH
  case "$2" in $TM) a=$W/copy;; $WD) b=$W/copy;; $CI) c=$W/copy;; $ST) d=$W/copy;; $RH) e=$W/copy;; esac
  if ! python3 -I test-webappiconshown.py "$a" "$b" "$c" "$d" "$e" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
nonotepending() { sed 's/^        if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }$/        if (rc == 0) unlink(pending.fileSystemRepresentation);/'; }
nonotenow() { sed 's/^    if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }$/    if (rc == 0) unlink(pending.fileSystemRepresentation);/'; }
nonotelater() { awk '{ print } /if \(AppRunsFrom\(physical, 0\)\) \{/ && !d { print "        IconShownNote(appID);"; d = 1 }'; }
nomarkdrop() { sed 's/BOOL hadPending = IsRealDir(physical) \&\& Exists(pendingMark) \&\& unlink(pendingMark.fileSystemRepresentation) == 0;/BOOL hadPending = NO;/'; }
nomarkback() { sed 's/if (hadPending \&\& IsRealDir(physical) \&\& !WriteFileAtomic(pendingMark/if (0 \&\& !WriteFileAtomic(pendingMark/'; }
nowatch() { sed 's/^    WDIconShownWatch();$//'; }
anyfront() { sed 's/^    if (!v) return;$//'; }
onepass() { sed 's/for (int pass = 0; pass < 3; pass++)/for (int pass = 0; pass < 1; pass++)/'; }
wrongclear() { sed 's/"_ISInvalidateCacheEntriesForBundleIdentifier"/"ISInvalidateCacheEntriesForBundleIdentifier"/'; }
nocallshown() { sed 's/^        if (appID) WDIconShown(appID);$//'; }
nocall() { sed 's/    if (frontChanged \&\& bid.length) MSBDWebAppDockNoteFront(bid);.*$//'; }
mainthread() { sed 's/dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{/dispatch_async(dispatch_get_main_queue(), ^{/'; }
nowait() { sed 's/if (ok) { finish(YES, @"the request answered YES"); return; }/{ finish(ok, @"the request answered"); return; }/'; }
shortwait() { sed 's/static const double kMSBDWebAppOpenWait = 25.0;/static const double kMSBDWebAppOpenWait = 5.0;/'; }
mtf "the registration after the app's end tells SpringBoard nothing" $TM nonotepending
mtf "the registration of an app not running tells SpringBoard nothing" $TM nonotenow
mtf "SpringBoard told while the app still runs (ok later)" $TM nonotelater
renamenotelater() { awk '{ print } /^    if \(AppRunsFrom\(physical, 0\)\) \{   \/\/ \(291d: never registered while it runs\)$/ { print "        IconShownNote(appID);" }'; }
mtf "307: a rename tells SpringBoard while the app still runs" $TM renamenotelater
mtf "Delete keeps the pending mark while it ends the app (NF-4)" $TM nomarkdrop
mtf "a failed delete loses the pending mark" $TM nomarkback
mtf "SpringBoard never listens for new icons" $WD nowatch
mtf "the front note for any app, not only web apps" $WD anyfront
mtf "only one reload pass" $WD onepass
mtf "IconServices' clear looked up by another name" $WD wrongclear
mtf "the note does not reach WDIconShown" $WD nocallshown
mtf "the front change does not reach MSBDWebAppDock.m" $CI nocall
mtf "Settings' Open request on the main thread" $ST mainthread
mtf "Settings' Open believes the request's NO at once" $ST nowait
mtf "Settings' Open waits less than Aerial's 12 s question" $RH shortwait
[ $fails = 0 ] && echo "test-webappiconshown: all checks pass" || { echo "test-webappiconshown: checks FAILED"; exit 1; }
