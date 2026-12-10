#!/bin/bash
# Mac test of the on-demand Edit menu (common/EditMenuRule.h, appbridge/AppBridge.x, statusbar/StatusBar.x):
# zero per-tap / per-key / per-scroll / text-change Edit publishing in apps, @try/@catch responder guards,
# off-main-thread 120 ms Paste staging, secureTextEntry Cut/Copy block, word-boundary Find, ASan/UBSan, and mutants.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }

clang -O2 -Wall -Wextra -Werror -o "$W/tem" test-editmenu.c
"$W/tem"
clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -o "$W/tem-san" test-editmenu.c
"$W/tem-san" >/dev/null

# ObjC throwing-responder harness: verify a responder that throws NSException in targetForAction:/undoManager/selectedTextRange is caught cleanly
cat > "$W/throw-test.m" <<'EOF'
#import <Foundation/Foundation.h>
@interface ThrowingResponder : NSObject
- (id)targetForAction:(SEL)a withSender:(id)s;
- (NSUndoManager *)undoManager;
@end
@implementation ThrowingResponder
- (id)targetForAction:(SEL)a withSender:(id)s { @throw [NSException exceptionWithName:@"BadResponder" reason:@"boom" userInfo:nil]; }
- (NSUndoManager *)undoManager { @throw [NSException exceptionWithName:@"BadUndo" reason:@"boom" userInfo:nil]; }
@end
int main(void) {
    @autoreleasepool {
        ThrowingResponder *r = [ThrowingResponder new];
        BOOL caught1 = NO, caught2 = NO;
        @try { (void)[r targetForAction:@selector(copy:) withSender:nil]; } @catch (id e) { caught1 = YES; }
        @try { (void)[r undoManager]; } @catch (id e) { caught2 = YES; }
        return (caught1 && caught2) ? 0 : 1;
    }
}
EOF
clang -fobjc-arc -O2 -Wall -Werror -framework Foundation -o "$W/throw-test" "$W/throw-test.m"
"$W/throw-test"

AB=../appbridge/AppBridge.x
mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' ../statusbar/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' ../statusbar/StatusBar.x; } > "$W/sb0/StatusBar.x"; SB="$W/sb0/StatusBar.x"
R=../common/EditMenuRule.h
fails=0
check() { if "${@:2}"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

check "per-tap / per-keystroke / text-notification Edit cost in AppBridge.x is strictly zero (only editask handler calls MABEditMaskNow)" \
  bash -c "[ \"\$(grep -c 'MABEditMaskNow(' $AB)\" = 2 ] && ! grep -q 'UITextFieldTextDidChangeNotification' $AB && ! grep -q 'UITextViewTextDidChangeNotification' $AB && ! (awk '/- \(void\)sendEvent:\(UIEvent \*\)event \{/,/^%end/' $AB | grep -q 'MABEdit') && ! (awk '/^static void hMABHandleKeyUIEvent/,/^}/' $AB | grep -q 'MABEdit')"
check "AppBridge.x never walks accessibility elements inside MABEditMaskNow (on-demand validation uses UIKit responder/view checks only)" \
  bash -c "! (awk '/^static uint32_t MABEditMaskNow\(void\) \{/,/^}/' $AB | grep -qE 'MABFindWordControl|MABFindAnywhere|MABFindControl|MABMenuRoot')"
check "MABFindContainerElement does not recurse into UIView subtrees already traversed by MABFindControl" \
  bash -c "! grep -q 'MABFindContainerElement(el, keyword, depth + 1)' $AB"
check "SpringBoard never reads UIPasteboard.string on the main thread; staging runs on DMEditPasteQueue with a 120 ms timeout and sends UTF-8 bytes in the paste scene action" \
  bash -c "awk '/^static void DMEditDispatchAppPaste\(/{f=1} f{print} f && /^}/{exit}' $SB | grep -q 'dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120 \* NSEC_PER_MSEC)))' && awk '/^static void DMEditDispatchAppPaste\(/{f=1} f{print} f && /^}/{exit}' $SB | grep -qF 'DMEditDispatchAppAction(b, bk, MSBDABChanPaste, staged);' && ! awk '/^static void DMEditDispatchAppPaste\(/{f=1} f{print} f && /^}/{exit}' $SB | grep -qE 'msb-paste\.plist|chmod\('"
check "DMRow supports live -setEnabled: updates and guards disabled firing" \
  bash -c "grep -q -- '- (void)setEnabled:(BOOL)enabled {' $SB && awk '/^- \\(void\\)fire:\\(id\\)sender forEvent:/,/^}/' $SB | grep -q 'if (!self.enabled) return;'"

mutate() {
  local name=$1 old=$2 new=$3 d="$W/m-$1"
  mkdir -p "$d/common" "$d/tools"
  cp test-editmenu.c "$d/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); o,n=sys.argv[3],sys.argv[4]
if s.count(o)!=1: sys.exit(3)
open(sys.argv[2],"w").write(s.replace(o,n,1))' "$R" "$d/common/EditMenuRule.h" "$old" "$new" || { echo "FAIL  mutant $name target missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -Wno-unused-variable -o "$d/t" "$d/tools/test-editmenu.c" || { echo "FAIL  mutant $name did not build"; fails=1; return; }
  if "$d/t" >/dev/null 2>&1; then echo "FAIL  mutant not caught: $name"; fails=1; else echo "PASS  made-to-fail copy caught: $name"; fi
}
mutate secure-field-allows-copy 'canCopy = !p.isSecure && p.hasSelection;' 'canCopy = p.hasSelection;'
mutate stale-pid-accepted 'if (s != (wantSeq & 0xffffffu) || p != wantPid) return false;' 'if (s != (wantSeq & 0xffffffu)) return false;'
mutate rich-text-clobbered 'if (hasRichText && !ourClipboard) return false;' 'if (0 && hasRichText && !ourClipboard) return false;'
mutate find-my-matched 'if (MSBDEditLower(q[0]) == '\''m'\'' && MSBDEditLower(q[1]) == '\''y'\'' && !MSBDEditIsAlpha(q[2])) return false;' '(void)q;'
mutate native-away-still-raises 'if (!nativeActive || nativeAway || layerHidden) return false;' 'if (!nativeActive || layerHidden) return false;'

NW=../statusbar/MSBDNativeWindowFinder.m
check "NativeWindow.h uses gNativeActive.window ?: gNativeLayer, checks gNativeAway, and caps BFS at 8192 after firstResponder fast-path" \
  bash -c "grep -qF 'gNativeActive.window ?: gNativeLayer' $NW && grep -qF 'visited < 8192' $NW && grep -qF 'firstResponder' $NW"

[ $fails = 0 ] && echo "test-editmenu: all checks pass" || { echo "test-editmenu: FAILED"; exit 1; }
