#!/bin/bash
# FEATURE: webapps
# Mac test of the web app start refused when its engine is not there (417 K6; common/WebEngine.h MSBDWebAppEngineLinkMissing, the start guard in
# statusbar/MSBDWebAppDock.m):
#   1. test-webappenginelink.m: the link shapes (engine there, moved aside and back, a new pin not set up, no engine folder, link chains; no
#      Frameworks, a real folder, ENOTDIR, ELOOP, a link to a file, odd paths), plain and under ASan + UBSan
#   2. made-to-fail copies of WebEngine.h (each must be caught)
#   3. wiring: the foreground guard refuses before the age check and shows 334's alert on the main thread (Settings' Open told), the silent one
#      shows nothing, both only for a gecko app with the pinned engine not ready
set -e
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-twlink.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0

CC="xcrun clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation"
$CC -o "$W/twlink" test-webappenginelink.m
mkdir -p "$W/run-main"
"$W/twlink" "$W/run-main" || fails=1

xcrun clang -O1 -g -fobjc-arc -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation -o "$W/twlink-asan" test-webappenginelink.m
mkdir -p "$W/run-asan"
if ASAN_OPTIONS=detect_leaks=0 "$W/twlink-asan" "$W/run-asan" > /dev/null; then echo "PASS  ASan + UBSan clean"; else echo "FAIL  ASan + UBSan run"; fails=1; fi

# ---- made-to-fail copies of WebEngine.h
HE=../common/WebEngine.h
mtf() {
  local name="$1" fn="$2" d="$W/mtf-$RANDOM"
  mkdir -p "$d"
  cp ../common/WebEngineAge.h "$d/"
  "$fn" < "$HE" > "$d/WebEngine.h"
  if cmp -s "$d/WebEngine.h" "$HE"; then echo "FAIL  made-to-fail ($name): the copy did not change"; fails=1; return; fi
  mkdir -p "$d/run"
  if $CC -DWLINK_HEADER="\"$d/WebEngine.h\"" -o "$d/t" test-webappenginelink.m > /dev/null 2>&1 \
     && ! perl -e 'alarm 20; exec @ARGV' "$d/t" "$d/run" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($name): caught"; else echo "FAIL  made-to-fail ($name): not caught"; fails=1; fi
}
nevermissing()  { sed 's/return errno == ENOENT;   \/\/ (417)/return NO;   \/\/ (417)/'; }
anyerror()      { sed 's/return errno == ENOENT;   \/\/ (417)/return YES;   \/\/ (417)/'; }
nolstat()       { sed 's/if (!fw || lstat(fw, \&lst) != 0) return NO;/if (!fw) return NO; (void)lst;/'; }
mtf "a dangling link lets the start go on (the K6 crash)" nevermissing
mtf "any stat error refuses (ENOTDIR / ELOOP refused)" anyerror
mtf "no Frameworks entry refused" nolstat

# ---- wiring
M=../statusbar/MSBDWebAppDock.m
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() {   # $1 file, $2 the function's first line (plain substring): its body, to the first line that is a lone }
  awk -v head="$2" '!f && index($0, head) && index($0, "{") {f=1} f {print} f && /^}/ {exit}' "$1" > "$W/fn"; [ -s "$W/fn" ]
}
order_ok() {   # $1 file, $2 needle1, $3 needle2: needle1 appears before needle2
  awk -v a="$2" -v b="$3" 'index($0, a) && !i {i=NR} index($0, b) && !j {j=NR} END{exit !(i && j && i < j)}' "$1"
}

check "WebEngine.h: MSBDWebAppEngineLinkMissing is one lstat + one stat, YES only for ENOENT" \
  "fn $HE 'static inline BOOL MSBDWebAppEngineLinkMissing(NSString *bundlePath)' && grep -q 'lstat(fw, &lst)' \$W/fn && grep -q 'stat(fw, &st) == 0) return NO;' \$W/fn \
   && grep -q 'return errno == ENOENT;' \$W/fn && ! grep -q -E 'open\\(|unlink|rename|mkdir|write' \$W/fn"

check "MSBDWebAppDock.m: WDEngineMissingFor = a gecko app of the record, its Frameworks link leading nowhere, the pinned engine not ready" \
  "fn $M 'static BOOL WDEngineMissingFor(' && grep -q 'MSBDWebAppIsID(bundleID)' \$W/fn && grep -q 'isEqual:@\"gecko\"' \$W/fn \
   && grep -q 'MSBDWebAppEngineLinkMissing(' \$W/fn && grep -q '!WDEngineReady()' \$W/fn \
   && grep -q '^static BOOL WDEngineReady(void);' $M && grep -q '^static void WDEngineNoteEnded(NSString \*bundleID);' $M"

check "MSBDWebAppDock.m: the silent guard refuses a missing engine before the age check and shows nothing" \
  "fn $M 'BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) {' && order_ok \$W/fn 'WDEngineMissingFor(bundleID)' 'WDEngineAgeCheck(' \
   && ! grep -q -E 'WDEngineNoteEnded|WDEngineAlertShow|WDEngineAgeAlert|WDEngineAgePostBlocked' \$W/fn"

check "MSBDWebAppDock.m: the foreground guard refuses a missing engine before the age check: Settings' Open told, 334's alert on the main thread" \
  "fn $M 'BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) {' && order_ok \$W/fn 'WDEngineMissingFor(bundleID)' 'WDEngineAgeCheck(' \
   && order_ok \$W/fn 'WDEngineMissingFor(bundleID)' 'WDEngineAgePostBlocked(bundleID)' \
   && order_ok \$W/fn 'WDEngineAgePostBlocked(bundleID)' 'WDEngineNoteEnded(' \
   && grep -q 'NSThread isMainThread' \$W/fn && grep -q 'dispatch_async(dispatch_get_main_queue()' \$W/fn"

check "MSBDWebAppDock.m: 334's end path unchanged (an app that did start and ended still gets the alert)" \
  "fn $M 'void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {' && grep -q 'WDEngineNoteEnded(bundleID)' \$W/fn \
   && fn $M 'static void WDEngineNoteEnded(NSString *bundleID) {' && grep -q 'if (WDEngineReady()) return;' \$W/fn"

# (514b, 544 E2: the same link with the pinned engine ready = a web app the update could not rebuild)
check "MSBDWebAppDock.m: WDLeftBehind = a gecko app of the record, its Frameworks link leading nowhere, the pinned engine ready" \
  "fn $M 'static BOOL WDLeftBehind(NSString *bundleID) {' && grep -q 'MSBDWebAppIsID(bundleID)' \$W/fn && grep -q 'isEqual:@\"gecko\"' \$W/fn \
   && grep -q 'MSBDWebAppEngineLinkMissing(.*) && WDEngineReady()' \$W/fn"

check "MSBDWebAppDock.m: both guards refuse such an app before the age check; the silent one shows and asks nothing" \
  "fn $M 'BOOL MSBDWebAppEngineBlocksOpenSilent(NSString *bundleID) {' && order_ok \$W/fn 'WDLeftBehind(bundleID)' 'WDEngineAgeCheck(' && ! grep -q 'WDUpdateShow' \$W/fn \
   && fn $M 'BOOL MSBDWebAppEngineBlocksOpen(NSString *bundleID) {' && order_ok \$W/fn 'WDLeftBehind(bundleID)' 'WDEngineAgeCheck(' && grep -q 'WDUpdateShow(b)' \$W/fn"

check "MSBDWebAppDock.m: its tap asks for the tool's look and the alert ends with that look's answer" \
  "fn $M 'static void WDUpdateShow(NSString *bundleID) {' && grep -q 'MSBDWebAppAsk(@\"reconcile\", nil)' \$W/fn && grep -q 'WDEngineAlertShow(' \$W/fn \
   && fn $M 'static NSString *WDEngineAlertText(BOOL *over) {' && grep -q 'MSBDWebAppAnswerPath(gWDUpdateAsk)' \$W/fn && grep -q 'MSBDWebAppUpdateMessage(' \$W/fn"

check "MSBDWebAppDock.m: a web app waits for its engine = not there, not updated yet, or the engine complete for under 10 s; the crash notice asks it for dyld's ends only" \
  "fn $M 'BOOL MSBDWebAppWaitsForEngine(NSString *bundleID) {' && order_ok \$W/fn 'MSBDWebAppIsID(bundleID)' 'lstat(' && grep -q 'st_mtimespec.tv_sec < 10' \$W/fn \
   && grep -q 'return WDEngineMissingFor(bundleID) || WDLeftBehind(bundleID);' \$W/fn \
   && fn ../statusbar/MSBDCrashReporter.m 'static void DMCrashPresentAlert(MSBDCrashSummary *summary' && order_ok \$W/fn 'summary.byDyld && MSBDWebAppWaitsForEngine(' 'evaluateBundle:'"

S=../statusbar/macstatusbarprefs/MSBWebAppsController.m
check "Settings: the look and Download Again both say when a web app could not be updated" \
  "fn $S '- (BOOL)msb_sayNotUpdated:(NSString *)line {' && grep -q 'kMSBDWebAppNotUpdated' \$W/fn && [ \$(grep -c 'msb_sayNotUpdated:line\]' $S) = 2 ]"

# ---- 563: Settings' Download Again is there for every failed state. The page's own method, taken from its source, on states a file holds: with too
# little storage or no network the line says "try again", so there must be a button to tap.
fn $S '- (NSString *)msb_engineLine:(BOOL *)changed {'
{ printf '#import <Foundation/Foundation.h>\n#include "WebEngine.h"\n#undef kMSBDWebEngineState\n#define kMSBDWebEngineState "%s/state.plist"\n@interface P : NSObject\n@end\n@implementation P\n' "$W"
  cat "$W/fn"; cat <<'M'
@end
int main(void) { @autoreleasepool {
    struct { const char *phase, *error; BOOL again; } row[] = {
        { "failed", "The web engine is missing. Tap Download Again to get the web engine.", YES },
        { "failed", "The web engine needs 442 MB of free storage; this iPad has 120 MB. Free some storage and try again.", YES },
        { "failed", "This iPad isn't connected to the internet.", YES },
        { "ready", "", NO }, { "downloading", "", NO }, { "unpacking", "", NO }, { "absent", "", NO },
    };
    int bad = 0;
    for (unsigned i = 0; i < sizeof row / sizeof *row; i++) {
        NSDictionary *st = @{ @"phase": @(row[i].phase), @"error": @(row[i].error), @"tag": @kMSBDWebEngineTag, @"source": @"own", @"bytes": @0, @"total": @0, @"at": @([[NSDate date] timeIntervalSince1970]), @"pid": @1 };
        [st writeToFile:@kMSBDWebEngineState atomically:YES];
        BOOL changed = !row[i].again;
        NSString *line = [[P new] msb_engineLine:&changed];
        if ([line isEqual:@"Not downloaded"] != row[i].again) { bad = 1; printf("      %s: the row says \"%s\"\n", row[i].phase, line.UTF8String); }
        if (changed != row[i].again) { bad = 1; printf("      %s, \"%s\": the button is %s\n", row[i].phase, line.UTF8String, changed ? "there" : "missing"); }
    }
    return bad;
} }
M
} > "$W/again.m"
if $CC -o "$W/again" "$W/again.m" && "$W/again"; then echo "PASS  Settings: Download Again for every failed state (missing, too little storage, no network), only then"
else echo "FAIL  Settings: Download Again for every failed state (missing, too little storage, no network), only then"; fails=1; fi

# (514b: the reason stands in the text below the row, so that text is built anew as soon as the state is another one: no old reason beside a download)
check "Settings: the text below the Web Engine row follows a failure's reason while the page is up" \
  "[ \$(grep -c '_engineWhy = MSBDWebEngineFailure(st)' $S) = 1 ] && fn $S '- (void)msb_refreshEngineRow {' \
   && order_ok \$W/fn 'isEqual:_engineWhy]) [self msb_rebuild]' 'specifierForID:@\"WA_ENGINE_STATE\"'"

# (563: removing the package deletes the web apps with their sign-ins; installed again over this one it keeps them)
OVER="MacStatusBar\&Dock's helper did not answer\. Try again; if it keeps happening, install MacStatusBar\&Dock again over this one\. Don't remove it first: that deletes your web apps\.\""
for f in ../common/WebEngine.h ../statusbar/MSBDWebAppHome.m $S; do
  if [ "$(grep -cE "$OVER" $f)" = 1 ] && [ "$(grep -c "did not answer\." $f)" = 1 ]; then echo "PASS  $(basename $f): no answer: installed again over this one, never removed first"
  else echo "FAIL  $(basename $f): no answer: installed again over this one, never removed first"; fails=1; fi
done

[ $fails = 0 ] && echo "test-webappenginelink: all checks and wiring pass" || { echo "test-webappenginelink: FAILED"; exit 1; }
