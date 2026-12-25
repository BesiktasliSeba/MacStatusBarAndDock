#!/bin/bash
# Mac test of Drop into Nested Folders (1.9.0, brief 261; design page F261-drop-into-nested-folders.md): the model
# (common/DropCascade.h, test-dropcascade.c: when the menu opens, where its columns go, which row is lit, when a column opens or the menu closes, where
# a release drops), then the wiring in statusbar/MSBDNativeWindowFinder.m (section DropCascade.h and its five places in Finder's drag), the watcher's
# tick, the Settings row and the crash map; the switch is on unless switched off (261b: never set = on, for new installs and updates). Made-to-fail copies of each site: each must fail. Mac only.
# 261c (review 269 261-R1..R3): no tick while a listing is awaited or the drag rests still, one answer for all asks of a listing in flight, cancel
# on leave, the bounded listing (cap, "More items", newest files in one pass), the crash map's coverage of the model's own functions (classified
# with make-crashmap.py's own code); made-to-fail copies of the model too (each must fail the model checks).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wextra -Wno-unused-function -Wno-unused-parameter -o "$W/t" test-dropcascade.c
"$W/t"
sed 's/^#define MSBD_DROP_CASCADE_SHIPPED 1/#define MSBD_DROP_CASCADE_SHIPPED 0/' ../common/DropCascade.h > "$W/DropCascade0.h"
mkdir -p "$W/held/common" "$W/held/tools"; cp "$W/DropCascade0.h" "$W/held/common/DropCascade.h"; cp test-dropcascade.c "$W/held/tools/"
clang -O2 -Wall -Wno-unused-function -o "$W/t0" "$W/held/tools/test-dropcascade.c"
"$W/t0"
fails=0
MC=$PWD/make-crashmap.py CLS=$W/cls.py
cat > "$CLS" <<'PY'
# (261c) make-crashmap.py's own load_rules + classify on the names and lines the model's functions have in a dSYM: each must be nestedFolderDrop
import sys
src = open(sys.argv[2]).read(); src = src[:src.rindex('\nmain()')]
g = {'__name__': 'cls'}; exec(compile(src, sys.argv[2], 'exec'), g)
targets, images, rules, titles = g['load_rules'](sys.argv[1])
hits = [0] * len(rules); d = object()
def c(name, fname, sec): return g['classify']('MacStatusBarCore', name, fname, sec, rules, d, hits)
heads = ['', '// ---- the drag ----', "// ---- the listing's bounds (261c) ----"]
names = ['_MSBDNCMove', '_MSBDNCDue', '_MSBDNCTick', '_MSBDNCHit', '_MSBDNCKeepTop', '_MSBDNCMoreRow', '_MSBDNCInTriangle', '_MSBDNCMove.cold.1']
bad = [(n, h) for n in names for h in heads if c(n, 'DropCascade.h', h) != 'nestedFolderDrop']
bad += [('_anyOtherName', h) for h in heads if c('_anyOtherName', 'DropCascade.h', h) != 'nestedFolderDrop']   # (the file rule: any name)
bad += [(n, 'no line row') for n in names if c(n, '', '') != 'nestedFolderDrop']                                 # (the sym rule: the name alone)
bad += [(n, 'section') for n in ['_DMNCList', '___DMNCFetch_block_invoke', '-[DMNCListing path]'] if c(n, 'DropCascade.h', '// ==== SECTION: DropCascade.h ====') == d]
bad += [(n, 'not ours') for n in ['_DMNativeWindowOpen', '_MSBDNativeTick'] if c(n, 'MSBDNativeWindowFinder.m', '// ---- the window ----') == 'nestedFolderDrop']
if bad: print('  classify:', bad); sys.exit(1)
PY
follows() { awk -v a="$1" -v b="$2" 'p && index($0, b) {f=1} {p = index($0, a) > 0} END {exit !f}'; }   # stdin: a line with $2 right after one with $1
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
sites() {   # $1: a dir with common/ statusbar/ tools/
  local n=0 F=$1/statusbar/MSBDNativeWindowFinder.m move endf fin spring dmove dend fetch root tick
  move=$(fn "$F" '__attribute__((noinline)) static void DMFinderDragMove(CGPoint sp, BOOL option) {')
  endf=$(fn "$F" 'static void DMFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) {')
  fin=$(fn "$F" 'static void DMFDFinish(DMFDrag *d, BOOL ok) {')
  spring=$(fn "$F" 'static BOOL DMNCSpring(DMFDrag *d, UIView *icon, NSString *dir, CGPoint sp, int kind) {')
  dmove=$(fn "$F" 'static BOOL DMNCDragMove(DMFDrag *d, CGPoint sp, BOOL option) {')
  dend=$(fn "$F" 'static BOOL DMNCDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option) {')
  fetch=$(fn "$F" 'static void DMNCFetch(NSString *path, void (^done)(DMNCListing *l)) {')
  root=$(fn "$F" 'static UIView *DMNCRootIn(UIView *host) {')
  tick=$(fn "$F" 'static void DMNCTimerFired(void) {')
  local list child close finished width kinds sect
  list=$(fn "$F" 'static void DMNCList(DMNCListing *l) {')
  child=$(fn "$F" 'static void DMNCOpenChildNow(int k, int r) {')
  close=$(fn "$F" 'static void DMNCClose(BOOL fade, NSString *why) {')
  finished=$(fn "$F" 'static void DMNCDragFinished(DMFDrag *d) {')
  width=$(fn "$F" 'static CGFloat DMNCWidth(DMNCListing *l, BOOL files) {')
  kinds=$(fn "$F" 'static NSData *DMNCKinds(DMNCListing *l, NSString *folder, DMFDrag *d, NSInteger *rows, BOOL *files) {')
  sect=$(awk 'index($0, "// ==== SECTION: DropCascade.h ====") == 1 {f=1} f {print} index($0, "// ==== END SECTION: DropCascade.h ====") == 1 {exit}' "$F")
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the hold switch ships (1)" "grep -q '^#define MSBD_DROP_CASCADE_SHIPPED 1 ' $1/common/DropCascade.h"
  sc "a move goes to the menus first, right after the picture is placed (they are in front of everything)" \
    "printf '%s\n' \"\$move\" | follows '    DMFDPlaceTile(d, sp);' '    if (DMNCDragMove(d, sp, option)) return;'"
  sc "resting on the Downloads stack and on a desktop folder ask the menus first, the Finder window spring otherwise" \
    "printf '%s\n' \"\$move\" | grep -qF 'if (!DMNCSpring(d, icon, iconDir, sp, 2)) DMFDSpringIcon(d, icon, iconDir, @\"the Downloads stack\");' && printf '%s\n' \"\$move\" | grep -qF 'if (deskIcon && !DMNCSpring(d, deskIcon, deskDir, sp, 1)) DMFDSpringIcon(d, deskIcon, deskDir, @\"a folder on the desktop\");'"
  sc "over another folder while the menus are open: off them (the leave delay), not closed at once; after the close the point is taken again" \
    "printf '%s\n' \"\$spring\" | follows '(armed or open for it already)' '    if (gNC.state == MSBD_NC_OPEN && gNCDrag == d) return YES;' && printf '%s\n' \"\$tick\" | follows '        DMNCClose(YES, @\"the drag moved away from it\");' '        if (d == gFD && !d.finished) DMFinderDragMove(p, d.option);'"
  sc "the switch off (or a drag on another display, the desktop's iPad icon, a drive being ejected): no menu, the spring as before" \
    "printf '%s\n' \"\$spring\" | grep -qF 'if (!icon || !dir.length || !DMFDOnIPad() || !DMNCSwitchOn()) return NO;' && printf '%s\n' \"\$spring\" | grep -qF '[v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD]' && grep -qF 'if (!MSBD_DROP_CASCADE_SHIPPED) return NO;' $F"
  sc "a release asks the menus first (after the Option state is taken)" \
    "printf '%s\n' \"\$endf\" | follows '    d.option = option;' '    if (DMNCDragEnd(d, sp, drop, option)) return;' && printf '%s\n' \"\$endf\" | follows 'if (DMNCDragEnd(d, sp, drop, option)) return;' '    if (!drop) {'"
  sc "a drop into a nested folder takes the drop's own path for that icon (Finder's rules, the questions, Undo)" \
    "printf '%s\n' \"\$dend\" | grep -qF 'if (gNCAnchorKind == 1) { if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMDesktopTakeDrop(d, sp, dest, YES); }' && printf '%s\n' \"\$dend\" | grep -qF 'else DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), @\"a folder in the Downloads stack'\''s menu\");'"
  sc "  ... released on the folder icon or away: the drag's own rules (NO)" \
    "printf '%s\n' \"\$dend\" | grep -F 'if (t == MSBD_NC_DROP_NOT_OURS || t == MSBD_NC_DROP_ANCHOR) { DMNCClose(YES, ' | grep -qF '); return NO; }'"
  sc "  ... the feedback only for a drop that really goes there (not into itself, nothing to do, not allowed)" \
    "printf '%s\n' \"\$dend\" | grep -qF 'BOOL copy = DMFDCopies(d, dest), ok = !DMFDNothingToDo(d, dest, copy) && DMFDMayDrop(d, dest, copy);'"
  sc "the end of any drag removes the menus (not a drop's feedback), and the listings go" \
    "printf '%s\n' \"\$fin\" | grep -qF 'DMNCDragFinished(d);' && grep -qF 'if (!gNCDropping && (gNC.state != MSBD_NC_IDLE || gNCRoot)) DMNCClose(NO, @\"the drag ended\");' $F"
  sc "the menu window stays shown while the menus are" "grep -qF '|| DMNCShowing(); }' $F"
  sc "the listing runs off the main thread" "printf '%s\n' \"\$fetch\" | follows '    dispatch_async(DMNCQueue(), ^{' '        DMNCList(l);'"
  sc "a move: the menus' look and timer from the model; away from them the drag's own rules go on" \
    "printf '%s\n' \"\$dmove\" | grep -qF 'if (hit == MSBD_NC_HIT_OUT) return NO;' && printf '%s\n' \"\$dmove\" | grep -qF 'DMNCSchedule();' && grep -qF 'double due = MSBDNCDue(&gNC, CACurrentMediaTime(), DMNCCached(gNCAnchorDir) != nil);' $F && grep -qF 'if (due < 0.0) { [gNCTimer invalidate]; gNCTimer = nil; gNCTimerAt = 0; return; }' $F"
  sc "the appearance: our menus' source, at open and on the watcher's tick" \
    "printf '%s\n' \"\$root\" | grep -qF 'gNCRoot.overrideUserInterfaceStyle = MSBDCCCore_DMSystemInterfaceStyle();' && grep -qF 'MSBD_INTERNAL void MSBDFinderDropCascadeStyleFollow(void) { if (gNCRoot) DMNCRefresh(); }' $F && grep -qF '    MSBDFinderDropCascadeStyleFollow();   // and a drag' $1/statusbar/MSBDCoreInit.x"
  sc "our menus' panel and rows (DMMakeBlur, the accent blue, Menu Bar Size)" \
    "grep -qF 'c.panel = DMMakeBlur(10.0);' $F && grep -qF 'static CGFloat DMNCRowH(void) { return MAX(22.0, MSBDCoreMenuRowH()); }' $F && grep -qF 'v.fill.backgroundColor = look == 2 || slotFill ? [UIColor systemBlueColor]' $F"
  sc "Settings > Desktop: Drop into Nested Folders, its own group with a footer, on unless switched off (261b)" \
    "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('$1/statusbar/macstatusbarprefs/Resources/Desktop.plist','rb'))['items']; r=[x for x in it if x.get('key')=='nestedFolderDrop']; g=[x for x in it if x.get('id')=='DESKTOP_NESTED_DROP_GROUP']; sys.exit(0 if len(r)==1 and r[0].get('default') is True and len(g)==1 and g[0].get('cell')=='PSGroupCell' and len(g[0].get('footerText',''))>20 and it.index(g[0])+1==it.index(r[0]) and r[0].get('label')=='Drop into Nested Folders' and r[0].get('defaults')=='com.besiktasliseba.macstatusbar' and r[0].get('PostNotification')=='com.besiktasliseba.macstatusbar.finder.pref' else 1)\" && grep -qF '#define MSBD_DROP_CASCADE_KEY \"nestedFolderDrop\"' $1/common/DropCascade.h"
  sc "the switch never set reads as on (the model's default, 1), a stored bool or number as itself; the install helper never freezes it off" \
    "grep -q '^#define MSBD_DROP_CASCADE_DEFAULT 1 ' $1/common/DropCascade.h && grep -qF '    return MSBDNCSwitchFrom(stored, truth);   // (never set: on, 261b)' $F && ! grep -q 'nestedFolderDrop' $1/macsettings/sshtoggled/main.m"
  sc "the crash map: a crash in its code turns the switch off (its default: on)" \
    "grep -q '^target nestedFolderDrop pref com.besiktasliseba.macstatusbar nestedFolderDrop 0 1 ' $1/tools/crashmap-rules.txt && grep -q '^sec MacStatusBarCore .*DropCascade.* nestedFolderDrop\$' $1/tools/crashmap-rules.txt && grep -q '^sym MacStatusBarCore .*DMNC.* nestedFolderDrop\$' $1/tools/crashmap-rules.txt"
  sc "261c: no tick while a row's folder is awaited (MSBDNCWaitList); its listing landing ticks once (MSBDNCListed), nothing polls" \
    "printf '%s\n' \"\$child\" | grep -qF '        MSBDNCWaitList(&gNC);' && printf '%s\n' \"\$child\" | grep -qF 'DMNCFetch(folder, ^(DMNCListing *x) { if (MSBDNCListed(&gNC, k, r)) DMNCTimerFired(); });' && printf '%s\n' \"\$spring\" | grep -qF 'DMNCFetch(dir, ^(DMNCListing *l) { if (gNC.state == MSBD_NC_ARMED && gNCDrag == d) DMNCTimerFired(); });'"
  sc "261c: a listing in flight: a second ask waits with the first (no queue hop per ask), all told once when it lands" \
    "printf '%s\n' \"\$fetch\" | grep -qF '    if (have) { if (done) [have.waiters addObject:[done copy]]; return; }' && printf '%s\n' \"\$fetch\" | grep -qF '            for (void (^b)(DMNCListing *) in w) b(l);' && [ \$(printf '%s\n' \"\$fetch\" | grep -c 'dispatch_async(DMNCQueue()') = 1 ]"
  sc "261c: cancel on leave: the menus closing, an armed folder left, another row lit and the drag's end stop what is still being read" \
    "printf '%s\n' \"\$close\" | grep -qF '    DMNCCancelListings(nil);' && printf '%s\n' \"\$dmove\" | grep -qF '{ MSBDNCReset(&gNC); DMNCCancelListings(nil); DMNCSchedule(); }' && printf '%s\n' \"\$dmove\" | grep -qF '        DMNCCancelListings(p);' && printf '%s\n' \"\$finished\" | grep -qF '    DMNCCancelListings(nil);' && printf '%s\n' \"\$list\" | grep -qF '    while (!end && !l.cancelled) {' && printf '%s\n' \"\$fetch\" | grep -qF '            if (l.cancelled) {'"
  sc "261c: the listing is bounded: item by item (a pool per 256), MSBD_NC_LIST_MAX items, MSBD_NC_ROWS_MAX rows, the newest files in one pass; nothing in the section reads or sorts a whole folder" \
    "printf '%s\n' \"\$list\" | grep -qF 'enumeratorAtURL:' && printf '%s\n' \"\$list\" | grep -qF 'NSDirectoryEnumerationSkipsSubdirectoryDescendants' && printf '%s\n' \"\$list\" | grep -qF '        @autoreleasepool {' && printf '%s\n' \"\$list\" | grep -qF 'if (read >= MSBD_NC_LIST_MAX) { inPart = YES; end = YES; break; }' && printf '%s\n' \"\$list\" | grep -qF 'MSBDNCKeepTop(dates, ids, &kept, MSBD_NC_FILES_SHOWN,' && printf '%s\n' \"\$list\" | grep -qF '[folders removeObjectsInRange:NSMakeRange(MSBD_NC_ROWS_MAX,' && printf '%s\n' \"\$width\" | grep -qF 'MSBDNCKeepTop(lens, idx, &have, 40,' && ! grep -qE 'contentsOfDirectoryAtURL|sortedArrayUsingComparator' <<< \"\$sect\""
  sc "261c: a column's last row says what was left out (MSBDNCMoreRow: N more folders, More items)" \
    "printf '%s\n' \"\$kinds\" | grep -qF 'if (MSBDNCMoreRow(0, l.readInPart, l.folders.count, l.folderCount) != MSBD_NC_MORE_NONE) [k appendBytes:&m length:1];' && printf '%s\n' \"\$kinds\" | grep -qF 'if (MSBDNCMoreRow(1, l.readInPart, l.files.count, l.fileCount) != MSBD_NC_MORE_NONE) [k appendBytes:&m length:1];'"
  sc "261c: the crash map names the model's own functions (sym MSBDNC, file DropCascade.h): make-crashmap.py's classify gives nestedFolderDrop" \
    "grep -q '^sym MacStatusBarCore .*|MSBDNC|.* nestedFolderDrop\$' $1/tools/crashmap-rules.txt && grep -q '^file MacStatusBarCore ^DropCascade.*nestedFolderDrop\$' $1/tools/crashmap-rules.txt && python3 -I - $1/tools/crashmap-rules.txt \"\$MC\" < \"\$CLS\" 2>&1"
  sc "the debug driver only in debug builds" "awk '/^#if/{st[++n]=\$0} /^#endif/{n--} index(\$0, \"static void DMNCTest(NSString *spec) {\") == 1 {for (i = 1; i <= n; i++) if (st[i] == \"#if DEBUG\") ok = 1; print ok + 0}' $F | grep -qx 1"
  return $n
}
mkdir -p "$W/s/tools" "$W/s/macsettings/sshtoggled"; cp -R ../common ../statusbar "$W/s/"; cp crashmap-rules.txt "$W/s/tools/"; cp ../macsettings/sshtoggled/main.m "$W/s/macsettings/sshtoggled/"
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/statusbar" "$W/s/tools" "$W/s/macsettings" "$W/m/"
  python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); assert sys.argv[2] in s; open(p,"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
F=statusbar/MSBDNativeWindowFinder.m
mut held common/DropCascade.h '#define MSBD_DROP_CASCADE_SHIPPED 1' '#define MSBD_DROP_CASCADE_SHIPPED 0'
mut nomove $F '    if (DMNCDragMove(d, sp, option)) return;' '    (void)0;'
mut nodebug $F '#if DEBUG
// ncas_<what> (debug)' '#if 1
// ncas_<what> (debug)'
mut nostackspring $F 'if (!DMNCSpring(d, icon, iconDir, sp, 2)) DMFDSpringIcon' 'DMFDSpringIcon'
mut closeatonce $F '    if (gNC.state == MSBD_NC_OPEN && gNCDrag == d) return YES;' '    (void)0;'
mut noretake $F '        if (d == gFD && !d.finished) DMFinderDragMove(p, d.option);' '        (void)p;'
mut noswitch $F 'if (!icon || !dir.length || !DMFDOnIPad() || !DMNCSwitchOn()) return NO;' 'if (!icon || !dir.length || !DMFDOnIPad()) return NO;'
mut elsewhere $F 'if (!icon || !dir.length || !DMFDOnIPad() || !DMNCSwitchOn()) return NO;' 'if (!icon || !dir.length || !DMNCSwitchOn()) return NO;'
mut noend $F '    if (DMNCDragEnd(d, sp, drop, option)) return;' '    (void)0;'
mut ownmove $F 'DMDesktopTakeDrop(d, sp, dest, YES); }' '[DMFinderOps() dm_moveItems:[d.items valueForKey:@"path"] to:dest copy:NO]; }'
mut nofinish $F '    DMNCDragFinished(d);   // (261' '    (void)d;   // (261'
mut mainlist $F '    dispatch_async(DMNCQueue(), ^{
        DMNCList(l);' '    dispatch_async(dispatch_get_main_queue(), ^{
        DMNCList(l);'
mut ownstyle $F 'gNCRoot.overrideUserInterfaceStyle = MSBDCCCore_DMSystemInterfaceStyle();' 'gNCRoot.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;'
mut notick statusbar/MSBDCoreInit.x '    MSBDFinderDropCascadeStyleFollow();' '    (void)0;'
mut defaultoff statusbar/macstatusbarprefs/Resources/Desktop.plist $'<true/>\n\t\t\t<key>defaults</key>\n\t\t\t<string>com.besiktasliseba.macstatusbar</string>\n\t\t\t<key>id</key>\n\t\t\t<string>DESKTOP_NESTED_DROP</string>' $'<false/>\n\t\t\t<key>defaults</key>\n\t\t\t<string>com.besiktasliseba.macstatusbar</string>\n\t\t\t<key>id</key>\n\t\t\t<string>DESKTOP_NESTED_DROP</string>'
mut nocrashmap tools/crashmap-rules.txt 'target nestedFolderDrop pref' 'target nestedFolderDropX pref'
mut nofooter statusbar/macstatusbarprefs/Resources/Desktop.plist '<string>DESKTOP_NESTED_DROP_GROUP</string>' '<string>DESKTOP_NESTED_GROUP</string>'
mut default0 common/DropCascade.h '#define MSBD_DROP_CASCADE_DEFAULT 1 ' '#define MSBD_DROP_CASCADE_DEFAULT 0 '
mut oldreader $F '    return MSBDNCSwitchFrom(stored, truth);   // (never set: on, 261b)' '    return stored == MSBD_NC_PREF_BOOL && truth;'
mut crashdefault0 tools/crashmap-rules.txt 'nestedFolderDrop 0 1 ' 'nestedFolderDrop 0 0 '
mut frozenoff macsettings/sshtoggled/main.m '              @[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6] ];' '              @[@"com.besiktasliseba.dockmagnification", @"enabled", @YES, @6],
              @[@"com.besiktasliseba.macstatusbar", @"nestedFolderDrop", @NO, @7] ];'
# 261c: the wiring
mut askhop $F '    if (have) { if (done) [have.waiters addObject:[done copy]]; return; }' '    if (have) { if (done) { void (^d2)(DMNCListing *) = [done copy]; dispatch_async(DMNCQueue(), ^{ dispatch_async(dispatch_get_main_queue(), ^{ DMNCListing *x = DMNCCached(path); if (x) d2(x); }); }); } return; }'
mut nowaitlist $F '        MSBDNCWaitList(&gNC);' '        (void)0;'
mut oldreopen $F 'DMNCFetch(folder, ^(DMNCListing *x) { if (MSBDNCListed(&gNC, k, r)) DMNCTimerFired(); });' 'DMNCFetch(folder, ^(DMNCListing *x) { if (gNC.state == MSBD_NC_OPEN && gNC.hotCol == k && gNC.hotRow == r && gNC.pendCol == k && gNC.pendRow == r) DMNCOpenChildNow(k, r); });'
mut readyalways $F 'double due = MSBDNCDue(&gNC, CACurrentMediaTime(), DMNCCached(gNCAnchorDir) != nil);' 'double due = MSBDNCDue(&gNC, CACurrentMediaTime(), 1);'
mut keepclose $F '    DMNCCancelListings(nil);   // (cancel on leave: what is still being read' '    (void)0;   // (cancel on leave: what is still being read'
mut keeprow $F '        DMNCCancelListings(p);' '        (void)p;'
mut keepend $F '    DMNCCancelListings(nil);   // (also after a drop' '    (void)0;   // (also after a drop'
mut keepreading $F '    while (!end && !l.cancelled) {' '    while (!end) {'
mut nocap $F 'if (read >= MSBD_NC_LIST_MAX) { inPart = YES; end = YES; break; }' '(void)inPart;'
mut wholelist $F '    NSMutableArray<NSArray *> *newest = [NSMutableArray array];' '    NSMutableArray<NSArray *> *newest = [NSMutableArray array]; (void)[[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:real] includingPropertiesForKeys:keys options:0 error:nil];'
mut sortwidth $F '    double lens[40]; int idx[40], have = 0;' '    names = [names sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return NSOrderedSame; }]; double lens[40]; int idx[40], have = 0;'
mut nomorerow $F 'if (MSBDNCMoreRow(0, l.readInPart, l.folders.count, l.folderCount) != MSBD_NC_MORE_NONE) [k appendBytes:&m length:1];' '(void)m;'
mut nosymmap tools/crashmap-rules.txt '(DMNC|MSBDNC|MSBDFinderDropCascade)' '(DMNC|MSBDFinderDropCascade)'
mut nofilemap tools/crashmap-rules.txt 'file MacStatusBarCore ^DropCascade\.h$ nestedFolderDrop' 'file MacStatusBarCore ^DropCascadeX\.h$ nestedFolderDrop'
# 261c: the model (each copy must fail the model checks of test-dropcascade.c)
mutc() {
  rm -rf "$W/mc"; mkdir -p "$W/mc/common" "$W/mc/tools"; cp ../common/DropCascade.h "$W/mc/common/"; cp test-dropcascade.c "$W/mc/tools/"
  python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); assert sys.argv[2] in s; open(p,"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/mc/common/DropCascade.h" "$2" "$3" || { echo "FAIL  model mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -w -o "$W/mc/t" "$W/mc/tools/test-dropcascade.c" || { echo "FAIL  model mutant $1 does not build"; fails=1; return; }
  if "$W/mc/t" > /dev/null; then echo "FAIL  model mutant $1 passed the model checks"; fails=1; else echo "PASS  model mutant $1 is caught"; fi
}
mutc armspin 'if (s->state == MSBD_NC_ARMED && s->inCol == -2 && listReady) MSBD_NC_SOONER' 'if (s->state == MSBD_NC_ARMED) MSBD_NC_SOONER'
mutc pendspin 'if (s->pendCol >= 0 && !s->pendWait && s->hotCol == s->pendCol && s->hotRow == s->pendRow) MSBD_NC_SOONER' 'if (s->pendCol >= 0) MSBD_NC_SOONER'
mutc reask 'if (s->pendCol >= 0 && !s->pendWait && t - s->pendAt' 'if (s->pendCol >= 0 && t - s->pendAt'
mutc staywaiting 'if (s->pendCol * 1000 + s->pendRow != wasPend) s->pendWait = 0;' '(void)wasPend;'
mutc scroll60 'if (s->inCol >= 0 && MSBDNCScrollDir(&s->col[s->inCol], s->lastY)) MSBD_NC_SOONER(1.0 / 60.0);' 'if (s->inCol >= 0 && MSBDNCScrolls(&s->col[s->inCol])) MSBD_NC_SOONER(1.0 / 60.0);'
mutc trirest 'if (s->triHeld) MSBD_NC_SOONER(' 'if (s->triOn && s->hotCol == s->triCol && s->hotRow == s->col[s->triCol].openRow) MSBD_NC_SOONER('
mutc keeptie 'while (i > 0 && v[i - 1] < x) i--;' 'while (i > 0 && v[i - 1] <= x) i--;'
mutc morecount 'if (readInPart) return MSBD_NC_MORE_ITEMS;' '(void)readInPart;'
[ $fails = 0 ] && echo "PASS  test-dropcascade" || { echo "FAIL  test-dropcascade"; exit 1; }
