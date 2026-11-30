#!/bin/bash
# Mac test of TabMute (common/TabMuteRule.h, tabmute/TabMute.x): empty Home Screen bare-Tab mute toggle via handleKeyUIEvent: + sendEvent:
# deduplication, editable text inputs (including WebKit _requiresKeyboardWhenFirstResponder with zero UIPasteboard access), terminal/editor
# exclusions, NOTIFY_TOKEN_INVALID handling, ASan/UBSan, and made-to-fail mutants.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

clang -O2 -Wall -Wextra -Werror -o "$W/ttm" test-tabmute.c
"$W/ttm"
clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -o "$W/ttm-san" test-tabmute.c
"$W/ttm-san" >/dev/null

TM=../tabmute/TabMute.x
R=../common/TabMuteRule.h
fails=0
check() { if "${@:2}"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

check "hooks both -[UIApplication handleKeyUIEvent:] (runtime-checked) and -[UIApplication sendEvent:] through TabShouldSwallowKeyEvent" \
  bash -c "grep -q 'NSSelectorFromString(@\"handleKeyUIEvent:\")' $TM && grep -q 'MSHookMessageEx(cls, sel, (IMP)hTMHandleKeyUIEvent' $TM && [ \"\$(grep -c 'TabShouldSwallowKeyEvent(event)' $TM)\" -ge 2 ]"
check "checks bare Tab keycode and modifiers before notify or responder-chain work" \
  bash -c "awk '/TabShouldSwallowKeyEvent\\(/,/^}/' $TM | awk '/_keyCode.*kHIDTab/{a=NR} /TabMuteSwitchedOff\\(\\)/{b=NR} /TabFocusedTargetKeepsTab\\(\\)/{c=NR} END{exit !(a && b > a && c > b)}'"
check "WebKit focus check uses _requiresKeyboardWhenFirstResponder and never touches UIPasteboard or canPerformAction:@selector(paste:)" \
  bash -c "grep -q '_requiresKeyboardWhenFirstResponder' $TM && ! grep -q 'UIPasteboard' $TM && ! grep -q 'paste:' $TM"
check "notify tokens initialize to NOTIFY_TOKEN_INVALID, never treating valid token 0 as unregistered" \
  bash -c "[ \"\$(grep -c 'NOTIFY_TOKEN_INVALID' $TM)\" -ge 4 ] && ! grep -q 'static int token = 0;' $TM"
check "pass-through handleKeyUIEvent: hook is marked transparent in crashmap-rules.txt" \
  grep -q 'hTMHandleKeyUIEvent' ../tools/crashmap-rules.txt

mutate() {
  local name=$1 old=$2 new=$3 d="$W/m-$1"
  mkdir -p "$d/common" "$d/tools"
  cp test-tabmute.c "$d/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); o,n=sys.argv[3],sys.argv[4]
if s.count(o)!=1: sys.exit(3)
open(sys.argv[2],"w").write(s.replace(o,n,1))' "$R" "$d/common/TabMuteRule.h" "$old" "$new" || { echo "FAIL  mutant $name target missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$d/t" "$d/tools/test-tabmute.c" || { echo "FAIL  mutant $name did not build"; fails=1; return; }
  if "$d/t" >/dev/null 2>&1; then echo "FAIL  mutant not caught: $name"; fails=1; else echo "PASS  made-to-fail copy caught: $name"; fi
}
mutate springboard-home-swallowed-by-focus-cmd 'if (!inSpringBoard && hasBareTabCommand) return true;' 'if (hasBareTabCommand) return true;'
mutate editable-text-lost 'if (excludedBundle || editableTextInput || terminalOrCodeView) return true;' 'if (excludedBundle || terminalOrCodeView) return true;'
mutate double-toggle-on-both-hooks 'if (MSBDTabMuteSameEvent(evPtr, stamp, st->lastDownEvent, st->lastDownStamp)) {' 'if (0 && MSBDTabMuteSameEvent(evPtr, stamp, st->lastDownEvent, st->lastDownStamp)) {'
mutate repeat-posts-toggle 'if (postToggleOut && !isRepeat) *postToggleOut = true;' 'if (postToggleOut) *postToggleOut = true;'

[ $fails = 0 ] && echo "test-tabmute: all checks pass" || { echo "test-tabmute: FAILED"; exit 1; }
