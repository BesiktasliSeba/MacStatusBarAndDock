#!/bin/bash
# test-pinsmtap.sh -- Mac test of Pin Window's Stage Manager tap-to-front and click-to-front hooks plus Zetsu level bands (1.8.9.4; on iPadOS 17.5.1, 16.7.7 and 18.5: a tap on a
# window behind a pinned one aborted SpringBoard into Safe Mode). The functions as built, cut out of statusbar/WindowPin.h (and DMSMCardOfView out of
# statusbar/StatusBar.x) and run with stand-ins (test-pinsmtap.m), plain and under AddressSanitizer + UndefinedBehaviorSanitizer; then copies with
# one piece of the fix taken back, each of which must fail; then the wiring. Also DMWindowPinKeepStagesOnTop, the engines' pinned stages (1.8.9.4:
# two pinned stages in one parent were swapped on every tick).
# MSBD_TEST_WINDOWPIN: another copy of statusbar/WindowPin.h, run alone (the code before the fix: the abort reproduced here).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-pinsmtap.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
if [ -n "${MSBD_TEST_WINDOWPIN:-}" ]; then P="$MSBD_TEST_WINDOWPIN"; else awk '/^\/\/ ==== SECTION: WindowPin\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: WindowPin\.h ====$/{exit} f{print}' "$W/m07view.x" > "$W/WindowPin.h"; P="$W/WindowPin.h"; fi
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"
mkdir -p "$W/m07"; { cat "$W/sb-m08/StatusBar.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"
X="$W/m07/StatusBar.x"
rc=0
fn() { awk -v s="$2" 'index($0, s) == 1 && !f {f=1; print; if ($0 !~ /\{ *(\/\/.*)?$/) exit; next} f {print} f && /^}/ {exit}' "$1"; }   # one function of a file, from its first line (a one-line one too)

build_and_run() {   # $1 the WindowPin.h copy, $2 a new directory, $3 extra flags, $4 quiet
    mkdir -p "$2"
    {
        fn "$X" 'static UIView *DMSMCardOfView(UIView *v) {'
        fn "$1" 'static BOOL DMPinRectIsFinite(CGRect r) {'
        hi=$(fn "$1" '__attribute__((noinline)) static BOOL DMPinTouchInsideHigherPinnedCard(')
        [ -n "$hi" ] || hi=$(fn "$1" 'static BOOL DMPinTouchInsideHigherPinnedCard(')
        echo "$hi"
        fn "$1" 'static NSHashTable *gPinSMContentViews;'
        note=$(fn "$1" 'static void DMPinSMNoteContentView(UIView *contentView) {')
        if [ -n "$note" ]; then echo "$note"; else echo 'static void DMPinSMNoteContentView(UIView *v) { (void)v; }   /* (not in this copy) */'; fi
        fn "$1" 'static void (*o_DMPinSMContentLayout)('
        fn "$1" '__attribute__((noinline)) static void DMPinSMContentLayout('
        fn "$1" '__attribute__((noinline)) static UIView *DMPinSMCardAtTouch('
        fn "$1" '__attribute__((noinline)) static UIView *DMPinSMTapCard('
        fn "$1" 'static BOOL (*o_DMPinSMTapForward)('
        fn "$1" '__attribute__((noinline)) static BOOL DMPinSMTapForward('
        after=$(fn "$1" '__attribute__((noinline)) static void DMPinAfterSMClickForward(')
        [ -n "$after" ] && echo "$after"
        fn "$1" 'static BOOL (*o_DMPinSMClickForward)('
        fn "$1" '__attribute__((noinline)) static BOOL DMPinSMClickForward('
        fn "$1" 'static BOOL gPinHidFS;'
        fn "$1" '__attribute__((noinline)) static void DMWindowPinShowHidden(void) {'
        fn "$1" '__attribute__((noinline)) static void DMWindowPinKeepStagesOnTop(void) {'
        fn "$1" '__attribute__((noinline)) static void DMWindowPinApplyZetsuLevels('
    } > "$2/pinsmtap-gen.h"
    clang -fobjc-arc -fobjc-arc-exceptions -DDEBUG=1 -Wall -Werror -Wno-unused-function -I"$2" $3 -framework Foundation -framework CoreGraphics \
        -o "$2/t" test-pinsmtap.m 2>"$2/cc.txt" || { [ -n "$4" ] || cat "$2/cc.txt"; return 99; }
    local out st
    out=$(ASAN_OPTIONS=detect_leaks=0 "$2/t" 2>&1); st=$?
    [ -n "$4" ] || echo "$out"
    return "$st"
}

echo "-- 1. The hook as built ($P)"
build_and_run "$P" "$W/o2" "-O2" "" || rc=1
[ -n "${MSBD_TEST_WINDOWPIN:-}" ] && { [ "$rc" -eq 0 ] && echo "ALL PASS: test-pinsmtap (copy)" || echo "FAILED: test-pinsmtap (copy)"; exit "$rc"; }

echo "-- 2. The same under AddressSanitizer + UndefinedBehaviorSanitizer, and at -O0"
build_and_run "$P" "$W/san" "-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined" "" >/dev/null || { echo "FAIL  sanitizer run"; rc=1; }
[ "$rc" -eq 0 ] && echo "PASS  sanitizer run"
# (and unoptimised: objects an optimised build frees at once live on in the autorelease pool there, as a stage of the last case)
build_and_run "$P" "$W/o0" "-O0" "" >/dev/null && echo "PASS  -O0 run" || { echo "FAIL  -O0 run"; rc=1; }

echo "-- 3. Made to fail: each copy takes one piece of the fix back and must fail"
k=0
mtf() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$P" > "$d/WindowPin.h"
    if cmp -s "$d/WindowPin.h" "$P"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    build_and_run "$d/WindowPin.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf "the hook reads its first argument as the window card again (the pre-fix code)" 's/card = DMPinSMTapCard\(gesture, t\);/card = (UIView *)gesture;/'
mtf "the card taken only from the recognizer's view, not from the touch" 's/UIView \*card = t \? DMSMCardOfView\(t\.view\) : nil;/UIView *card = nil; (void)t;/'
mtf "a window card passed as the first argument not read as its own card" 's/if \(\[arg isKindOfClass:\[UIView class\]\]\) return DMSMCardOfView\(\(UIView \*\)arg\);\n//'
mtf "the pinned window's own tap ranked as no card (every tap on a pinned window refused)" 's/DMPinTouchInsideHigherPinnedCard\(card, t\)/DMPinTouchInsideHigherPinnedCard(nil, t)/'
mtf "Apple asked with our card instead of its own recognizer" 's/o_DMPinSMTapForward\(self, _cmd, gesture, touch\)/o_DMPinSMTapForward(self, _cmd, card ?: gesture, touch)/'
mtf "the card under the touch's point not looked for (on the 17.5.1 iPad both views are UISystemGestureView)" 's/    if \(!card && t\) card = DMPinSMCardAtTouch\(t\);[^\n]*\n//'
mtf "the lowest card at the point taken instead of the one on top" 's/if \(!best \|\| z >= bestZ\)/if (!best || z > bestZ + 1e9)/'
mtf "the stage's content views not kept (no card can be found at a point)" 's/    \[gPinSMContentViews addObject:contentView\];\n//'
mtf "a stage whose window is hidden searched for the tapped card" 's/if \(!content\.window \|\| content\.window\.hidden \|\| content\.hidden \|\| /if (!content.window || /'
mtf "our title bar above a card not counted with it" 's/if \(DMSMEngine\(\)\) r = CGRectMake\(r\.origin\.x, r\.origin\.y - kSMBarH, r\.size\.width, r\.size\.height \+ kSMBarH\);\n            if \(!CGRectContainsPoint\(r, sp\)\) continue;\n            double z/if (!CGRectContainsPoint(r, sp)) continue;\n            double z/'
mtf "the engines' pinned stages brought up on every tick again (no per-parent order check)" 's/if \(!over && MSBDPinTailInOrder\(idx, n, \(long\)subs\.count\)\) continue;/(void)over;/'
mtf "the last pin gone: nobody looks at the windows it hid (1.9.5: they stay invisible)" 's/if \(DMWindowPinSkipped\(\) \|\| gWindowPinState\.count == 0\) \{ DMWindowPinShowHidden\(\); return; \}/if (DMWindowPinSkipped() || gWindowPinState.count == 0) return;/'
mtf "the last pin gone: every window shown again, also one minimized, closing or on another desktop" 's/boolValue\] \|\| \[objc_getAssociatedObject\(st, kStageClosingKey\) boolValue\] \|\| DMStageMinimized\(st\)\) continue;[^\n]*/boolValue] \&\& 0) continue;/'
mtf "the last pin gone: windows hidden by somebody else shown too" 's/        if \(!\[objc_getAssociatedObject\(st, kPinHiddenFSKey\) boolValue\]\) continue;\n//'
mtf "the second argument read as a touch without asking its class" 's/UITouch \*t = \[touch isKindOfClass:\[UITouch class\]\] \? \(UITouch \*\)touch : nil;/UITouch *t = (UITouch *)touch;/'
mtf "click-to-front helper reads its argument as a recognizer without asking its class" 's/UIView \*v = \[gesture isKindOfClass:\[UIGestureRecognizer class\]\] \? \(\(UIGestureRecognizer \*\)gesture\)\.view : \(\[gesture isKindOfClass:\[UIView class\]\] \? \(UIView \*\)gesture : nil\);/UIView *v = ((UIGestureRecognizer *)gesture).view;/'
mtf "Zetsu unpinned windows start at unpinnedTop even when windows are pinned (tying at kZetsuFrontLevel)" 's/CGFloat uTop = pinned\.count \? MIN\(unpinnedTop, pTop - 0\.01 \* \(CGFloat\)pinned\.count\) : unpinnedTop;/CGFloat uTop = unpinnedTop;/'

echo "-- 4. Wiring"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
ens() { fn "$P" '__attribute__((noinline)) static void DMPinEnsureSMHooks(void) {'; }
check "DMPinEnsureSMHooks hooks the tap-to-front question with DMPinSMTapForward (only where SpringBoard has it with these bare types)" \
    "ens | grep -qF 'SEL sTap = NSSelectorFromString(@\"_shouldTapToBringItemContainerForward:receiveTouch:\");' && ens | grep -qF 'MSHookMessageEx(gmCls, sTap, (IMP)DMPinSMTapForward, (IMP *)&o_DMPinSMTapForward);'"
check "DMPinSMTapForward and its original take the first two arguments as objects of any class (id), never as a view and a touch" \
    "grep -qF 'static BOOL (*o_DMPinSMTapForward)(id, SEL, id, id);' $P && grep -qF '__attribute__((noinline)) static BOOL DMPinSMTapForward(id self, SEL _cmd, id gesture, id touch) {' $P"
check "the Stage Manager engine's and the Dock's hooks of the same question take its first argument as the recognizer too" \
    "grep -qF 'static BOOL DMSMTapForwardTouch(id self, SEL _cmd, id g, id touch) {' $X && grep -qF '_shouldTapToBringItemContainerForward:(UIGestureRecognizer *)g receiveTouch:(UITouch *)touch' ../dock/Dock.x"
check "every iPadOS that has the tap-to-front question (16.7.7, 17.5.1, 18.5) has it as B32@0:8@16@24 (tools/hooktypes-ipados.txt)" \
    "[ \"\$(grep -F -- '-[SBFluidSwitcherGestureManager _shouldTapToBringItemContainerForward:receiveTouch:]' hooktypes-ipados.txt | awk -F'\t' '{print \$1\" \"\$3}' | tr '\n' ' ')\" = '16.7.7 B32@0:8@16@24 17.5.1 B32@0:8@16@24 18.5 B32@0:8@16@24 ' ]"
check "the card lookup is kept out of line (the tap hook's crash-map rule is transparent: a fault in the lookup stays Pin Window's)" \
    "grep -qF '__attribute__((noinline)) static UIView *DMPinSMTapCard(id arg, UITouch *t) {' $P && grep -qF '^_*DMPinSM(ContentLayout|TapForward|ClickForward)\$ transparent' crashmap-rules.txt"
check "DMPinSMClickForward takes its argument as id and keeps DMPinAfterSMClickForward and DMPinTouchInsideHigherPinnedCard out of line" \
    "grep -qF 'static BOOL (*o_DMPinSMClickForward)(id, SEL, id);' $P && grep -qF '__attribute__((noinline)) static BOOL DMPinSMClickForward(id self, SEL _cmd, id gesture) {' $P && grep -qF '__attribute__((noinline)) static void DMPinAfterSMClickForward(id gesture) {' $P && grep -qF '__attribute__((noinline)) static BOOL DMPinTouchInsideHigherPinnedCard(UIView *candidateCard, UITouch *touch) {' $P"
# No hit-test hook (1.8.9.4, review SHOULD-FIX-2): the one 1.8.9.2 wrote checked "@@:{{dd}}@", a type string no iPadOS has, so it never went in;
# the pinned cards are the content view's last subviews in rank order, so UIKit's own hit test reaches them first.
nohit() {   # $1 a WindowPin.h copy
    ! fn "$1" '__attribute__((noinline)) static void DMPinEnsureSMHooks(void) {' | grep -q 'MSHookMessageEx(contentCls, sHit' \
      && ! grep -qE 'DMPinSMContentHitTest|DMPinSMHitTestOverride' "$1" \
      && fn "$1" '__attribute__((noinline)) static void DMPinApplySMContentLayout(UIView *contentView) {' | grep -qF 'for (UIView *pv in pinnedCards) [contentView bringSubviewToFront:pv];'
}
check "the pin's own ordering of a stage notes its content view first (DMPinApplySMContentLayout: the first tap after a pin finds its card)" \
    "fn $P '__attribute__((noinline)) static void DMPinApplySMContentLayout(UIView *contentView) {' | sed -n 4p | grep -qxF '    if (hasPins) DMPinSMNoteContentView(contentView);' \
     && fn $P '__attribute__((noinline)) static void DMPinSMContentLayout(UIView *self, SEL _cmd) {' | grep -qF 'DMPinApplySMContentLayout(self);'"
check "no hit-test hook: the pinned cards are put last among the content view's subviews (in rank order), where UIKit's hit test looks first" "nohit $P"
# Each type string DMPinEnsureSMHooks checks before a hook is what MSBDHookBareTypes (common/HookTypes.h) makes of that method's types on every
# iPadOS with Stage Manager (16.7.7, 17.5.1, 18.5; tools/hooktypes-ipados.txt, read from Apple's IPSWs); a method the class only inherits from UIView
# (layoutSubviews) has the types every other class's entry for it has there. A string none of them has keeps its hook out everywhere.
cat > "$W/bare.m" <<'EOF'
#include "../common/HookTypes.h"
int main(int argc, char **argv) { for (int i = 1; i < argc; i++) { char b[160]; printf("%s\n", MSBDHookBareTypes(argv[i], b, sizeof b) ? b : "?"); } return 0; }
EOF
cp "$W/bare.m" ./.test-pinsmtap-bare.m && clang -fobjc-arc -framework Foundation -o "$W/bare" ./.test-pinsmtap-bare.m 2>"$W/bare-cc.txt"; rm -f ./.test-pinsmtap-bare.m
types_ok() {   # $1 a WindowPin.h copy; prints each hook's verdict, returns 1 on any mismatch
    local body n=0 bad=0 cv sv want cls sel encs got
    body=$(fn "$1" '__attribute__((noinline)) static void DMPinEnsureSMHooks(void) {')
    while IFS='|' read -r cv sv want; do
        [ -n "$cv" ] || continue
        n=$((n + 1))
        cls=$(printf '%s\n' "$body" | sed -n "s/.*Class $cv = objc_getClass(\"\([A-Za-z_]*\)\");.*/\1/p" | head -1)
        sel=$(printf '%s\n' "$body" | sed -n -e "s/.*SEL $sv = @selector(\([A-Za-z_:]*\));.*/\1/p" -e "s/.*SEL $sv = NSSelectorFromString(@\"\([A-Za-z_:]*\)\");.*/\1/p" | head -1)
        encs=$(awk -F'\t' -v m="-[$cls $sel]" '($1 == "16.7.7" || $1 == "17.5.1" || $1 == "18.5") && $2 == m {print $3}' hooktypes-ipados.txt)
        [ -n "$encs" ] || encs=$(awk -F'\t' -v s=" $sel]" '($1 == "16.7.7" || $1 == "17.5.1" || $1 == "18.5") && substr($2, length($2) - length(s) + 1) == s {print $3}' hooktypes-ipados.txt)
        got=$(printf '%s\n' $encs | xargs "$W/bare" 2>/dev/null | sort -u | tr '\n' ' ')
        if [ -n "$cls" ] && [ -n "$sel" ] && [ -n "$encs" ] && [ "$got" = "$want " ]; then echo "      -[$cls $sel] \"$want\" = iPadOS's"
        else echo "      -[$cls $sel] checks \"$want\", iPadOS has: ${got:-(none found)}"; bad=1; fi
    done < <(printf '%s\n' "$body" | sed -n 's/.*DMPinMethodTypesOK(\([A-Za-z]*\), \([A-Za-z]*\), "\([^"]*\)").*/\1|\2|\3/p')
    [ "$n" -ge 3 ] && [ "$bad" = 0 ]
}
check "every type string DMPinEnsureSMHooks checks is the one iPadOS 16.7.7, 17.5.1 and 18.5 have (else that hook never goes in)" "types_ok $P"
hook_mtf() {   # $1 what, $2 perl, $3 the check that must fail on the copy
    local d="$W/hm$((++k))"; mkdir -p "$d"
    perl -0777 -pe "$2" "$P" > "$d/WindowPin.h"
    if cmp -s "$d/WindowPin.h" "$P"; then echo "FAIL  mutation unchanged: $1"; rc=1; return; fi
    if "$3" "$d/WindowPin.h" >/dev/null 2>&1; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
hook_mtf "the tap hook's type string mistyped (as the 1.8.9.2 hit-test one was)" 's/DMPinMethodTypesOK\(gmCls, sTap, "B\@:\@\@"\)/DMPinMethodTypesOK(gmCls, sTap, "B\@:\@{\@}")/' types_ok
hook_mtf "the 1.8.9.2 hit-test hook put back with its type string" 's/(    \/\/ \(no hit-test hook)/    SEL sHit = \@selector(hitTest:withEvent:);\n    if (DMPinMethodTypesOK(contentCls, sHit, "\@\@:{{dd}}\@")) {\n        MSHookMessageEx(contentCls, sHit, (IMP)DMPinSMContentHitTest, (IMP *)&o_DMPinSMContentHitTest);\n    }\n$1/' types_ok
hook_mtf "  ... and the same put back with the right string (the hook itself is not wanted)" 's/(    \/\/ \(no hit-test hook)/    SEL sHit = \@selector(hitTest:withEvent:);\n    if (DMPinMethodTypesOK(contentCls, sHit, "\@\@:{dd}\@")) {\n        MSHookMessageEx(contentCls, sHit, (IMP)DMPinSMContentHitTest, (IMP *)&o_DMPinSMContentHitTest);\n    }\n$1/' nohit
check "no em dashes in the new files" "! grep -n \$'\\xe2\\x80\\x94' test-pinsmtap.m test-pinsmtap.sh"

[ "$rc" -eq 0 ] && echo "ALL PASS: test-pinsmtap" || echo "FAILED: test-pinsmtap"
exit "$rc"
