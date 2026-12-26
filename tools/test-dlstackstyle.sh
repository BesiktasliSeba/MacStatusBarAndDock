#!/bin/bash
# test-dlstackstyle.sh -- Settings > Dock > Downloads > Stack Style, the tweak's own Downloads stack (default) or a Mac one
# (fan / grid, the newest items piled on the Dock icon), with the smoothness work in both: the list kept warm and opened at
# once, the search waiting for a pause in the typing, rows used again, thumbnails of a closed panel not decoded.
# 1. The plain-C rules (common/DownloadsStackStyle.h): C11 -O2 -Werror -Wpedantic, then under AddressSanitizer + UndefinedBehaviorSanitizer.
# 2. Mac Catalyst UIKit: the real -fillList:, DMDLRowPoolKey and -searchTyped cut out of dock/Downloads.m, run on stand-ins (rows made, listings run).
# 3. The wiring, read from Downloads.m, DownloadProgress.h, Dock.x, the Dock's settings page, Finder.h and the crash map.
# 4. Made-to-fail copies: each takes one part out and must fail.
# The hold switch MSBD_DL_STYLE_SHIPPED (common/DownloadsStackStyle.h): 0 in 1.8.9.5 (switched off: the first open after a Downloads From change
# could show the old layout), 1 again in 1.8.9.6 with that fixed at its three causes, each checked here: Downloads From's rows post
# MSBD_DL_SOURCES_NOTIFY and the Dock reads the warm list again on it (part 3); the warm list keeps the Downloads From settings it was read with and
# never opens the stack under others (part 2, the real DMDLSourcesKeyFrom / DMDLWarmUsable); an open fan or grid is built again when its new count
# calls for another shape (part 1, MSBDDLMacRebuild; part 3, -dm_applyMac:). Part 3 also checks the switch's three places stay one switch: the
# entry points test the constant, the markers sit under it, the row and held-features.txt follow it.
set -u
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
line() { awk -v h="$2" 'index($0, h) == 1 {print; exit}' "$1"; }

# run <root dir> <work dir> <quiet>: the number of failed parts (99: not built)
run() {
  local R=$1 d=$2 q=$3 n=0 out
  mkdir -p "$d"
  local H=$R/common/DownloadsStackStyle.h D=$R/dock/Downloads.m P=$R/dock/DownloadProgress.h X=$R/dock/Dock.x
  local PL=$R/dock/dockmagnificationprefs/Resources/Root.plist F=$R/statusbar/MSBDNativeWindowFinder.m C=$R/tools/crashmap-rules.txt HF=$R/tools/held-features.txt
  mkdir -p "$d/common"; cp "$H" "$d/common/" 2>/dev/null || { [ -n "$q" ] || echo "FAIL  no DownloadsStackStyle.h"; return 99; }
  # 1. rules
  xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -I"$d/common" -o "$d/tc" test-dlstackstyle.c 2>"$d/cc1.txt" || { [ -n "$q" ] || cat "$d/cc1.txt"; return 99; }
  out=$("$d/tc"); [ $? -eq 0 ] || n=$((n + 1)); [ -n "$q" ] || echo "$out" | sed 's/^PASS  /PASS  rules: /'
  xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer -Wall -Wextra -Werror -I"$d/common" -o "$d/ta" test-dlstackstyle.c 2>"$d/cc2.txt" \
    || { [ -n "$q" ] || cat "$d/cc2.txt"; return 99; }
  out=$("$d/ta" 2>&1); [ $? -eq 0 ] || n=$((n + 1)); [ -n "$q" ] || echo "$out" | tail -1 | sed 's/^PASS  /PASS  rules under ASan + UBSan: /'
  # 2. the real code cut out, in Mac Catalyst
  awk 'index($0, "@interface DMDownload : NSObject") == 1 {f=1} f {print} f && index($0, "@implementation DMDownloadSource") == 1 {g=1; next} g && /^@end/ {exit}' "$D" > "$d/ds-model.inc"
  line "$D" 'static CGFloat DMDownloadRowTop(' > "$d/ds-rowtop.inc"
  fn "$D" 'static NSString *DMDLRowPoolKey(' > "$d/ds-poolkey.inc"
  fn "$D" '- (NSArray<UIView *> *)fillList:(NSArray<DMDownload *> *)items {' > "$d/ds-fill.inc"
  fn "$D" '- (void)searchTyped {' > "$d/ds-typed.inc"
  fn "$D" 'static NSString *DMDLSourcesKeyFrom(id safari, id apps) {' > "$d/ds-srckey.inc"
  fn "$D" 'static BOOL DMDLWarmUsable(void) {' > "$d/ds-warm.inc"
  for f in ds-model ds-rowtop ds-poolkey ds-fill ds-typed ds-srckey ds-warm; do [ -s "$d/$f.inc" ] || { [ -n "$q" ] || echo "FAIL  $f not found in Downloads.m"; return 99; }; done
  xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror -I"$d" -I"$d/common" \
        -framework UIKit -framework CoreGraphics -o "$d/tsim" test-dlstackstyle-sim.m 2>"$d/cc3.txt" || { [ -n "$q" ] || cat "$d/cc3.txt"; return 99; }
  out=$("$d/tsim" 2>&1); [ $? -eq 0 ] || n=$((n + 1)); [ -n "$q" ] || echo "$out" | sed 's/^PASS  /PASS  Catalyst: /'
  # 3. the wiring
  local s=0
  ck() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; s=$((s + 1)); fi; }
  local present toggle dismiss loadthumb layoutpic setstyle contains shouldrx applym
  present=$(fn "$D" '- (void)presentItems:(NSArray<DMDownload *> *)items sources:(NSArray<DMDownloadSource *> *)sources fromIcon:(UIView *)icon {')
  toggle=$(fn "$D" '- (void)toggleFromIcon:(UIView *)icon {')
  dismiss=$(fn "$D" '- (void)dismissAnimated:(BOOL)animated {')
  loadthumb=$(fn "$D" 'static void DMLoadThumbnailIn(DMDownload *d, unsigned long gen, void (^done)(UIImage *image)) {')
  layoutpic=$(fn "$D" '- (void)dm_layoutPicture {')
  setstyle=$(fn "$D" 'void DMDownloadsSetStyle(int style) {')
  contains=$(fn "$D" 'BOOL DMDownloadsPanelContainsTouch(UITouch *touch) {')
  shouldrx=$(fn "$D" '- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {')
  applym=$(fn "$D" '- (void)dm_applyMergedItemsInOpenPanel {')
  hasin() { printf '%s\n' "$1" | grep -qF -- "$2"; }
  order() { local t=$1 last=0 ln p; shift; for p in "$@"; do ln=$(printf '%s\n' "$t" | grep -nF -m1 -- "$p" | cut -d: -f1); [ -n "$ln" ] && [ "$ln" -gt "$last" ] || return 1; last=$ln; done; }
  ck "1.8.9.6, shipped: the Stack Style row on the Dock's settings page right after Show Downloads in Dock, Tweak (List and Search) by default or Mac (Fan and Grid)" \
     'plutil -lint -s "$PL" >/dev/null && [ "$(plutil -convert json -o - "$PL" | /usr/bin/python3 -I -c "import json,sys; s=json.load(sys.stdin)[\"items\"]; i=[k for k,x in enumerate(s) if x.get(\"id\")==\"DOWNLOADS_STACK_STYLE\"]; r=s[i[0]] if len(i)==1 else {}; print(len(i)==1 and s[i[0]-1].get(\"label\")==\"Show Downloads in Dock\" and r.get(\"key\")==\"downloadsStackStyle\" and r.get(\"default\")==\"tweak\" and r.get(\"validValues\")==[\"tweak\",\"mac\"] and r.get(\"defaults\")==\"com.besiktasliseba.dockmagnification\" and r.get(\"PostNotification\")==\"com.besiktasliseba.dockmagnification/prefsChanged\")")" = True ]'
  ck "  ... MSBD_DL_STYLE_SHIPPED 1 (the one switch), and the stored value read through it" \
     '[ $(grep -c "^#define MSBD_DL_STYLE_SHIPPED " "$H") = 1 ] && grep -qx "#define MSBD_DL_STYLE_SHIPPED 1" "$H" && grep -qxF "static inline int MSBDDLStyleFromPref(const char *v) { return MSBD_DL_STYLE_SHIPPED ? MSBDDLStyleRule(v) : MSBD_DL_STYLE_TWEAK; }" "$H"'
  ck "  ... the switch kept in place for a later hold: the setter, the fan or grid, the pile and the pile's follow each still test the constant" \
     'hasin "$setstyle" "style = MSBD_DL_STYLE_SHIPPED && style == MSBD_DL_STYLE_MAC ? MSBD_DL_STYLE_MAC : MSBD_DL_STYLE_TWEAK;" && hasin "$present" "if (MSBD_DL_STYLE_SHIPPED && gDLStyle == MSBD_DL_STYLE_MAC) { [self dm_presentMacItems:items fromIcon:icon window:window]; return; }" && fn "$D" "- (BOOL)dm_layoutPile {" | grep -qF "if (!MSBD_DL_STYLE_SHIPPED || gDLStyle != MSBD_DL_STYLE_MAC || !n" && fn "$D" "static void DMDLPileItemsChanged(void) {" | grep -qF "if (!MSBD_DL_STYLE_SHIPPED || gDLStyle != MSBD_DL_STYLE_MAC) return;" && [ $(grep -cE "gDLStyle [!=]= MSBD_DL_STYLE_MAC" "$D") = 4 ]'
  ck "  ... the Mac style's two feature markers under the switch (#if MSBD_DL_STYLE_SHIPPED) and no longer held in tools/held-features.txt (the release must carry them)" \
     '( for m in downloads-mac-style downloads-mac-pile; do [ $(grep -cF "DM_FEATURE_MARK(\"$m\")" "$D") = 1 ] && grep --before-context=1 -F "DM_FEATURE_MARK(\"$m\")" "$D" | head -1 | grep -qx "#if MSBD_DL_STYLE_SHIPPED" && grep --after-context=1 -F "DM_FEATURE_MARK(\"$m\")" "$D" | tail -1 | grep -qx "#endif" && ! grep -q "^$m " "$HF" || exit 1; done )'
  ck "1.8.9.6 cause 1: Downloads From's two rows (Safari, Other Apps) post MSBD_DL_SOURCES_NOTIFY when changed" \
     '[ "$(plutil -convert json -o - "$PL" | /usr/bin/python3 -I -c "import json,sys; s=json.load(sys.stdin)[\"items\"]; r=[x for x in s if x.get(\"key\") in (\"downloadsSafari\",\"downloadApps\")]; print(len(r)==2 and all(x.get(\"PostNotification\")==\"com.besiktasliseba.dockmagnification/downloadsSourcesChanged\" for x in r))")" = True ] && grep -qF "#define MSBD_DL_SOURCES_NOTIFY \"com.besiktasliseba.dockmagnification/downloadsSourcesChanged\"" "$H"'
  ck "  ... the Dock hears it: the folders watched again and the warm list read again, on the main queue" \
     'fn "$P" "static void DMDLEnsureObserversInstalled(void) {" | grep -qF "notify_register_dispatch(MSBD_DL_SOURCES_NOTIFY, &srcTok, dispatch_get_main_queue(), ^(int t) { DMDownloadsSyncWatch(gDLSnapWanted); });" && fn "$P" "void DMDownloadsSyncWatch(BOOL showDownloads) {" | grep -qF "DMDLSnapshotStale();"'
  ck "1.8.9.6 cause 2: the warm list keeps the Downloads From settings it was read with (read before the sources, every read) and never opens the stack under others" \
     '[ $(grep -cF "NSString *key = DMDLSourcesKeyNow();" "$D") = 3 ] && [ $(grep -cE "DMDLSnapshotSet\\([a-z]+, [a-z]+, key\\);" "$D") = 3 ] && fn "$D" "static void DMDLSnapshotSet(" | grep -qF "gDLSnapKey = key;" && fn "$D" "static BOOL DMDLWarmUsable(void) {" | grep -qF "if (![gDLSnapKey isEqualToString:DMDLSourcesKeyNow()]) return NO;" && ( for f in "static void DMDLSnapshotRefresh(void) {" "- (void)toggleFromIcon:(UIView *)icon {" "- (void)dm_refreshOpenFromDisk {"; do order "$(fn "$D" "$f")" "NSString *key = DMDLSourcesKeyNow();" "DMDLStackSources();" || exit 1; done )'
  ck "1.8.9.6 cause 3: an open fan or grid whose count calls for another shape is built again (MSBDDLMacRebuild), with the grid's columns and rows as built" \
     'order "$(fn "$D" "- (void)dm_applyMac:")" "self.results = want;" "if (MSBDDLMacRebuild(self.macView, self.macGridCols, self.macGridRows, want.count, self.macDockSide != 0, self.macGridMaxRows)) { [self dm_rebuildMac]; return; }" "if (self.macView == MSBD_DL_VIEW_FAN) [self dm_fillFan]; else [self dm_fillGrid];" && fn "$D" "- (NSArray<UIView *> *)dm_buildGridIn:(UIWindow *)window {" | grep -qF "self.macGridCols = cols; self.macGridRows = MSBDDLGridRowsShown(n, cols, maxRows); self.macGridMaxRows = maxRows;" && fn "$D" "- (void)dm_rebuildMac {" | grep -qF "self.macView = MSBDDLMacView(self.results.count, self.macDockSide != 0);" && fn "$D" "- (void)dm_rebuildMac {" | grep -qF "[self dm_buildFanIn:window] : [self dm_buildGridIn:window];"'
  ck "Dock.x reads Stack Style with its settings (start and every change) and hands it to the stack" \
     'grep -qF "CFPropertyListRef sv = DMCopyPref(CFSTR(MSBD_DL_STYLE_KEY));" "$X" && grep -qF "DMDownloadsSetStyle(MSBDDLStyleFromPref(st[0] ? st : NULL));" "$X"'
  ck "  ... live: an open stack closes, the icon is drawn again; at the start (no icon yet) nothing of UIKit is asked" \
     'hasin "$setstyle" "if (!gDLIconViews.count) return;" && hasin "$setstyle" "[p dismissAnimated:NO];" && hasin "$setstyle" "[v setNeedsLayout];"'
  ck "-presentItems: opens the Mac style's fan or grid with the same items (merged with the downloads coming), after the same Dock hold and outside tap" \
     'order "$present" "items = DMMergeActiveAndCompleted(self.completedItems);" "[self raiseHostWindow:window];" "self.outsideTap = outsideTap;" "if (MSBD_DL_STYLE_SHIPPED && gDLStyle == MSBD_DL_STYLE_MAC) { [self dm_presentMacItems:items fromIcon:icon window:window]; return; }" "const CGFloat width = 360.0"'
  ck "the Mac style: Automatic view (MSBDDLMacView), the stack's own rows in a Mac look, Esc and the Dock watch as the tweak's" \
     'grep -qF "self.macView = MSBDDLMacView(items.count, dockSide != 0);" "$D" && grep -qF "initWithDownload:items[i] width:0 look:DMDLLookFan" "$D" && grep -qF "initWithDownload:items[i] width:cw look:DMDLLookGrid" "$D" && [ $(grep -cF "[self dm_wireMacRow:row];" "$D") = 2 ] && fn "$D" "- (void)dm_presentMacItems:" | grep -qF "[self holdKeys:YES];" && fn "$D" "- (void)dm_presentMacItems:" | grep -qF "[self startDockWatch];"'
  ck "  ... downloads coming update in place, others rebuild it (it stays a fan or a grid while open)" \
     'hasin "$applym" "if (self.macView) { [self dm_applyMac:wantResults]; return; }" && fn "$D" "- (void)dm_applyMac:" | grep -qF "[row dm_updateActiveFromDownload:d];"'
  ck "  ... the fan is only its items: a touch elsewhere goes through and closes it; the Dock takes touches off its items" \
     'grep -A3 "^- (UIView \*)hitTest:(CGPoint)point withEvent:(UIEvent \*)event {" "$D" | grep -qF "return (v == self || [v isKindOfClass:[UIScrollView class]]) ? nil : v;" && hasin "$shouldrx" "if (self.macView == MSBD_DL_VIEW_FAN) return [self.panel hitTest:p withEvent:nil] == nil;" && hasin "$contains" "if (p.macView == MSBD_DL_VIEW_FAN) {"'
  ck "  ... Open in Finder: Finder's window on the stack's folder (Finder.h exports it), else the folder as the tweak's button opens it" \
     'grep -qF "dlsym(RTLD_DEFAULT, \"MSBDFinderStackOpenFolder\")" "$D" && grep -q "^__attribute__((visibility(\"default\"))) BOOL MSBDFinderStackOpenFolder(NSString \*path) {" "$F" && fn "$D" "- (void)dm_openInFinder {" | grep -qF "if (!ok) DMOpenPath(src.folder, src.viaFiles);"'
  ck "  ... its Open in Finder arrows point up and right in any layout (a \"forward\" arrow turns round in the grid's right-to-left button)" \
     'fn "$D" "- (NSArray<UIView *> *)dm_buildGridIn:(UIWindow *)window {" | grep -qF "arrow.up.right.circle" && ! fn "$D" "- (NSArray<UIView *> *)dm_buildGridIn:(UIWindow *)window {" | grep -qF "arrow.up.forward" && fn "$D" "- (NSArray<UIView *> *)dm_fillFan {" | grep -qF "systemImageNamed:@\"arrow.up.right\""'
  ck "  ... the fan's list is set up as the tweak's (scrolling on, nothing to scroll, never bouncing): a finger's hold reaches the item (its menu)" \
     'fn "$D" "- (NSArray<UIView *> *)dm_buildFanIn:(UIWindow *)window {" | grep -qF "list.bounces = NO;" && ! fn "$D" "- (NSArray<UIView *> *)dm_buildFanIn:(UIWindow *)window {" | grep -qF "scrollEnabled = NO"'
  ck "an open stack (either style) follows the warm list when a watched folder changes (a finished download joins it), same sources only" \
     'fn "$D" "static void DMDLSnapshotSet(" | grep -qF "if (gDLStackOpen) DMDLOpenStackFollows(sources, items ?: @[]);" && hasin "$present" "gDLStackOpen = YES;" && hasin "$dismiss" "gDLStackOpen = NO;" && fn "$D" "static void DMDLOpenStackFollows(NSArray<DMDownloadSource *> *sources, NSArray<DMDownload *> *items) {" | grep -qF "!DMDLSameSources(p.sources, sources)"'
  ck "the Dock icon in the Mac style: the pile of the warm list newest items, drawn again only when what it shows changed; the folder otherwise" \
     'hasin "$layoutpic" "if ([self dm_layoutPile]) return;" && fn "$D" "- (BOOL)dm_layoutPile {" | grep -qF "if (self.image.image && [key isEqualToString:self.pileKey]) return YES;" && grep -qF "static void DMDLPileItemsChanged(void) {" "$D"'
  ck "warm list: a tap opens at once from it, then the folders are read again behind the open stack" \
     'order "$toggle" "if (DMDLWarmUsable()) {" "[self presentItems:gDLSnapItems sources:gDLSnapSources fromIcon:icon];" "[self dm_refreshOpenFromDisk];" && fn "$D" "static BOOL DMDLWarmUsable(void) {" | grep -qF "if (testNow != testThen"'
  ck "  ... read again when a watched folder changes (the download progress watch), when an app is hidden (654) and when the Dock's settings change; never while the stack is off the Dock" \
     '[ $(grep -cF "DMDLSnapshotStale();" "$P") = 4 ] && fn "$P" "static void DMDLHiddenAppsFollowOnQueue(void) {" | grep -qF "DMDLSnapshotStale();" && grep -qF "gDLSnapWanted = showDownloads;" "$P" && grep -qF "if (!gDLSnapWanted) return;" "$D"'
  ck "search: the field lists after a pause (searchTyped), Return lists first what was typed" \
     'grep -qF "[field addTarget:self action:@selector(searchTyped) forControlEvents:UIControlEventEditingChanged];" "$D" && fn "$D" "- (BOOL)textFieldShouldReturn:(UITextField *)textField {" | grep -qF "if (self.searchPending) [self searchChanged];"'
  ck "thumbnails: a closed panel's are not decoded (its close moves the generation on; the decode checks it first)" \
     'hasin "$dismiss" "gDLThumbGen++;" && hasin "$dismiss" "self.searchEdits++;" && hasin "$loadthumb" "if (gen && gen != gDLThumbGen) return;"'
  ck "crash map: the new code is Show Downloads in Dock's; the macOS folder's painter is its caller's" \
     'grep -qF "sym DockMagnification ^_*DMDesktop(DrawFolder|FolderFill)$ transparent" "$C" && grep -qF "DownloadsStackStyle\\.h)$ showDownloads" "$C"'
  n=$((n + s))
  return $n
}

run .. "$W/real" ""; rc=$?
[ $rc -eq 0 ] || { echo "FAIL  test-dlstackstyle ($rc failing parts)"; exit 1; }

# made-to-fail copies: one part out each, must fail
mtf() {   # name, file (relative to the root), perl substitution
  local name=$1 file=$2 sub=$3 d=$W/mtf-$RANDOM
  MT=$((MT + 1))
  mkdir -p "$d/root"
  for f in common/DownloadsStackStyle.h dock/Downloads.m dock/DownloadProgress.h dock/Dock.x dock/dockmagnificationprefs/Resources/Root.plist statusbar/MSBDNativeWindowFinder.m tools/crashmap-rules.txt tools/held-features.txt; do
    mkdir -p "$d/root/$(dirname "$f")"; cp "../$f" "$d/root/$f"
  done
  perl -0pi -e "$sub" "$d/root/$file"
  if cmp -s "../$file" "$d/root/$file"; then echo "FAIL  made-to-fail '$name': the change did not apply"; return 1; fi
  run "$d/root" "$d/w" q; local r=$?
  if [ $r -ne 0 ]; then echo "PASS  made-to-fail caught: $name"; return 0; fi
  echo "FAIL  made-to-fail NOT caught: $name"; return 1
}
m=0; MT=0
mtf "Automatic ignores a side Dock" common/DownloadsStackStyle.h 's/return \(!sideDock && count >= 1/return (count >= 1/' || m=$((m + 1))
mtf "the fan fits one more than the room" common/DownloadsStackStyle.h 's/int n = \(int\)floor\(room \/ step\) - 1;/int n = (int)floor(room \/ step);/' || m=$((m + 1))
mtf "the Mac style when never set" common/DownloadsStackStyle.h 's/return v && !strcmp\(v, "mac"\) \? MSBD_DL_STYLE_MAC : MSBD_DL_STYLE_TWEAK;/return v \&\& !strcmp(v, "tweak") ? MSBD_DL_STYLE_TWEAK : MSBD_DL_STYLE_MAC;/' || m=$((m + 1))
mtf "the pile not straight on top" common/DownloadsStackStyle.h 's/return k <= 0 \? 0.0 :/return k <= 0 ? 3.0 :/' || m=$((m + 1))
mtf "rows never used again" dock/Downloads.m 's/DMDownloadRow \*row = pk && !\[used containsObject:pk\] \? self.rowPool\[pk\] : nil;/DMDownloadRow *row = nil;/' || m=$((m + 1))
mtf "a replaced file keeps its old row (the key without the size)" dock/Downloads.m 's/d.date.timeIntervalSince1970, d.size, d.source/d.date.timeIntervalSince1970, 0LL, d.source/' || m=$((m + 1))
mtf "the pool unbounded" dock/Downloads.m 's/if \(self.rowPool.count > MSBD_DL_ROW_POOL_MAX\)\n/if (0)\n/' || m=$((m + 1))
mtf "every key lists (no pause)" dock/Downloads.m 's/!MSBDDLSearchPauseFires\(serial, p.searchEdits\)\) return;/0) return;/' || m=$((m + 1))
mtf "a cleared field waits too" dock/Downloads.m 's/    if \(!q.length\) \{ \[self searchChanged\]; return; \}\n    self.searchPending = YES;/    self.searchPending = YES;/' || m=$((m + 1))
mtf "the close leaves its thumbnails to decode" dock/Downloads.m 's/    gDLThumbGen\+\+;/    (void)0;/' || m=$((m + 1))
mtf "Dock.x never reads Stack Style" dock/Dock.x 's/DMDownloadsSetStyle\(MSBDDLStyleFromPref\(st\[0\] \? st : NULL\)\);/(void)st;/' || m=$((m + 1))
mtf "the fan takes every touch" dock/Downloads.m 's/    if \(self.macView == MSBD_DL_VIEW_FAN\) return \[self.panel hitTest:p withEvent:nil\] == nil;   \/\/ \(Stack Style Mac: the fan is only its items\)\n//' || m=$((m + 1))
mtf "the warm list not read again on a folder change" dock/DownloadProgress.h 's/            DMDLSnapshotStale\(\);   \/\/ \(an item came, went or was renamed: the warm list is read again, Downloads.m\)\n//' || m=$((m + 1))
mtf "the grid's arrow turning round again" dock/Downloads.m 's/systemImageNamed:\@"arrow.up.right.circle"/systemImageNamed:\@"arrow.up.forward.circle"/' || m=$((m + 1))
mtf "the fan's list not scrolling (the hold cancelled)" dock/Downloads.m 's/    list.bounces = NO; list.alwaysBounceVertical = NO;/    list.scrollEnabled = NO; list.alwaysBounceVertical = NO;/' || m=$((m + 1))
mtf "the open stack not following the folders" dock/Downloads.m 's/    if \(gDLStackOpen\) DMDLOpenStackFollows\(sources, items \?: @\[\]\);/    (void)gDLStackOpen;/' || m=$((m + 1))
mtf "the row left off the settings page while shipped" dock/dockmagnificationprefs/Resources/Root.plist 's/\t\t<dict>\n\t\t\t<key>PostNotification<\/key>\n\t\t\t<string>com.besiktasliseba.dockmagnification\/prefsChanged<\/string>\n\t\t\t<key>cell<\/key>\n\t\t\t<string>PSLinkListCell<\/string>\n\t\t\t<key>default<\/key>\n\t\t\t<string>tweak<\/string>\n(.*?\n)*?\t\t\t<string>DOWNLOADS_STACK_STYLE<\/string>\n(.*?\n)*?\t\t<\/dict>\n//' || m=$((m + 1))
mtf "the row's default Mac" dock/dockmagnificationprefs/Resources/Root.plist 's/(<key>default<\/key>\n\t\t\t<string>)tweak(<\/string>\n\t\t\t<key>defaults<\/key>\n\t\t\t<string>com.besiktasliseba.dockmagnification<\/string>\n\t\t\t<key>detail<\/key>\n\t\t\t<string>PSListItemsController<\/string>\n\t\t\t<key>id<\/key>\n\t\t\t<string>DOWNLOADS_STACK_STYLE)/${1}mac$2/' || m=$((m + 1))
mtf "held again (the constant 0)" common/DownloadsStackStyle.h 's/#define MSBD_DL_STYLE_SHIPPED 1/#define MSBD_DL_STYLE_SHIPPED 0/' || m=$((m + 1))
mtf "a stored mac read past the constant" common/DownloadsStackStyle.h 's/\{ return MSBD_DL_STYLE_SHIPPED \? MSBDDLStyleRule\(v\) : MSBD_DL_STYLE_TWEAK; \}/{ return MSBDDLStyleRule(v); }/' || m=$((m + 1))
mtf "the fan or grid opened past the constant" dock/Downloads.m 's/if \(MSBD_DL_STYLE_SHIPPED && gDLStyle == MSBD_DL_STYLE_MAC\) \{ \[self dm_presentMacItems/if (gDLStyle == MSBD_DL_STYLE_MAC) { [self dm_presentMacItems/' || m=$((m + 1))
mtf "the Mac style's marker not under the switch" dock/Downloads.m 's/#if MSBD_DL_STYLE_SHIPPED\n(    DM_FEATURE_MARK\("downloads-mac-style"\);\n)#endif\n/$1/' || m=$((m + 1))
mtf "the pile's marker still held in held-features.txt" tools/held-features.txt 's/\z/downloads-mac-pile - held again\n/' || m=$((m + 1))
mtf "cause 1: Safari's row posts nothing again" dock/dockmagnificationprefs/Resources/Root.plist 's/\t\t\t<key>PostNotification<\/key>\n\t\t\t<string>com.besiktasliseba.dockmagnification\/downloadsSourcesChanged<\/string>\n//' || m=$((m + 1))
mtf "cause 1: Other Apps' row posts the general note (no warm list read)" dock/dockmagnificationprefs/Resources/Root.plist 's/(<string>com.besiktasliseba.dockmagnification\/downloadsSourcesChanged<\/string>\n\t\t\t<key>cell<\/key>\n\t\t\t<string>PSLinkListCell)/<string>com.besiktasliseba.dockmagnification\/prefsChanged<\/string>\n\t\t\t<key>cell<\/key>\n\t\t\t<string>PSLinkListCell/' || m=$((m + 1))
mtf "cause 1: the Dock never hears Downloads From" dock/DownloadProgress.h 's/    notify_register_dispatch\(MSBD_DL_SOURCES_NOTIFY, .*\n//' || m=$((m + 1))
mtf "cause 2: the warm list used under any settings (the 1.8.9.5 check)" dock/Downloads.m 's/    if \(!\[gDLSnapKey isEqualToString:DMDLSourcesKeyNow\(\)\]\) return NO;\n//' || m=$((m + 1))
mtf "cause 2: the settings key read after the sources (a change meanwhile wrongly usable)" dock/Downloads.m 's/(        )NSString \*key = DMDLSourcesKeyNow\(\);   \/\/ \(before the sources[^\n]*\n(        NSArray<DMDownloadSource \*> \*sources = DMDLStackSources\(\);\n)/$1$2${1}NSString *key = DMDLSourcesKeyNow();\n/' || m=$((m + 1))
mtf "cause 2: Safari's switch left out of the settings key" dock/Downloads.m 's/return \[NSString stringWithFormat:\@"safari=%\@ apps=%\@", s, a\];/(void)s; return [NSString stringWithFormat:@"apps=%@", a];/' || m=$((m + 1))
mtf "cause 2: the apps' order counted (the same settings read as others)" dock/Downloads.m 's/a = \[\[ids sortedArrayUsingSelector:\@selector\(compare:\)\] componentsJoinedByString:\@","\];/a = [ids componentsJoinedByString:@","];/' || m=$((m + 1))
mtf "cause 3: the open stack never rebuilt (the 1.8.9.5 in-place fill)" dock/Downloads.m 's/    if \(MSBDDLMacRebuild\(self.macView, .*\n//' || m=$((m + 1))
mtf "cause 3: the rule rebuilds a grid only when the view changes" common/DownloadsStackStyle.h 's/return c != cols \|\| MSBDDLGridRowsShown\(count, c, maxRows\) != rows;/(void)c; return 0;/' || m=$((m + 1))
mtf "cause 3: the grid's rows as built not kept" dock/Downloads.m 's/self.macGridRows = MSBDDLGridRowsShown\(n, cols, maxRows\);/self.macGridRows = 1;/' || m=$((m + 1))
[ $m -eq 0 ] || { echo "FAIL  $m made-to-fail copies not caught"; exit 1; }
echo "PASS  test-dlstackstyle ($MT/$MT made-to-fail copies caught)"
exit 0
