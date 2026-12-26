#!/bin/bash
# test-restoretap.sh: the icon of an app tapped whose window the start brings back and that still draws unseen: it is shown at once, also when the other windows
# are back and the restore counts as over (692: up to 20 s the tap brought an unseen window forward). The real DMNoteOpenedBeforeRestore
# (statusbar/MSBDWindowState.x). Then a made-to-fail copy.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDWindowState.x; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
@interface UIView : NSObject @property (nonatomic, copy) NSString *app; @property (nonatomic) double alpha; @end
@implementation UIView @end
static BOOL gOver; BOOL gWindowSaveOnFlag(void) { return gOver; } static NSMutableSet *gOpenedBeforeRestore, *gRestoreHidden; static NSHashTable<UIView *> *gRestoreVeiled;
static NSString *DMStageBundle(UIView *v) { return v.app; } static void DMRestoreUnveil(UIView *v) { v.alpha = 1; [gRestoreVeiled removeObject:v]; } static void DMLog(NSString *s) {}
#define MSBD_INTERNAL
void MSBDRestoreShow(NSString *b);
#include "cut.inc"
static UIView *a, *b; static void fresh(BOOL over) { gOver = over; gOpenedBeforeRestore = nil; gRestoreHidden = [NSMutableSet setWithObject:@"slow"]; gRestoreVeiled = [NSHashTable hashTableWithOptions:NSPointerFunctionsStrongMemory]; a = [UIView new]; a.app = @"slow"; b = [UIView new]; b.app = @"other"; [gRestoreVeiled addObject:a]; [gRestoreVeiled addObject:b]; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    fresh(NO); DMNoteOpenedBeforeRestore(@"slow"); ok("tapped while the windows come back: shown now, noted as opened, as before", a.alpha == 1 && b.alpha == 0 && [gOpenedBeforeRestore containsObject:@"slow"] && !gRestoreHidden.count);
    fresh(YES); DMNoteOpenedBeforeRestore(@"slow"); ok("the others are back, this one still draws unseen: shown now", a.alpha == 1 && b.alpha == 0); ok("... and not noted for a restore that is over", !gOpenedBeforeRestore.count);
    fresh(YES); MSBDRestoreShow(@"slow"); ok("brought forward by Command-Tab, the Mac Switcher or Spotlight: shown now too (705)", a.alpha == 1 && b.alpha == 0 && !gOpenedBeforeRestore.count);
    fresh(YES); DMNoteOpenedBeforeRestore(@"third"); DMNoteOpenedBeforeRestore(nil); ok("another app, or none: nothing is shown early", a.alpha == 0 && b.alpha == 0);
    return bad; } }
EOM
go() { { awk '/^MSBD_INTERNAL void MSBDRestoreShow\(NSString \*bundleID\) \{/ {f=1} f {print} f && /^}/ {exit}' "$2"; awk '/^void DMNoteOpenedBeforeRestore\(NSString \*bundleID\) \{/ {f=1} f {print} f && /^}/ {exit}' "$2"; } > "$1/cut.inc"; clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real" "$W/m"; go "$W/real" "$S" || bad=1
if [ -z "$TREE" ]; then
  sed 's/^    if (bundleID\.length) for (UIView \*v in gRestoreVeiled\.allObjects)/    extern BOOL gWindowSaveOnFlag(void); if (bundleID.length \&\& !gWindowSaveOnFlag()) for (UIView *v in gRestoreVeiled.allObjects)/' "$S" > "$W/m/S"; cmp -s "$S" "$W/m/S" && { echo "FAIL  the copy did not change"; bad=1; }
  go "$W/m" "$W/m/S" | grep -q '^FAIL  the others are back' && echo "PASS  made to fail: only while the restore runs (up to 1.9.5.2)" || { echo "FAIL  not noticed: only while the restore runs"; bad=1; }
fi
if awk '/^static BOOL DMSurfaceWindowForApp\(NSString \*bundleID\) \{/ {f=1; n=NR} f && /^    MSBDRestoreShow\(bundleID\);/ {exit !(NR == n + 2)} f && /^}/ {exit 1}' "${TREE:-..}/statusbar/MSBDLegacyEngines.x"; then echo "PASS  whoever brings a window forward asks for that, before anything is looked up"; else echo "FAIL  a window can come forward unseen"; bad=1; fi
[ $bad = 0 ] && echo "PASS  test-restoretap" || echo "FAIL  test-restoretap"; exit $bad
