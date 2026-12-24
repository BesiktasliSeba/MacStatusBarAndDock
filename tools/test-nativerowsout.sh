#!/bin/bash
# Mac test of Apple's rows taken out of General, Keyboard and Accessibility while our Pointer and Keyboard pages show them (common/NativeEmbed.h
# MSNEHideRows, test-nativerowsout.m; brief 0478b), the rows' names in macsettings/NativeRows.x, then made-to-fail copies, each of which must be caught.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
mkdir -p "$W/inc/UIKit" "$W/common" "$W/tools"
printf '#import <Foundation/Foundation.h>\n@interface UIViewController : NSObject\n@end\n' > "$W/inc/UIKit/UIKit.h"
cp test-nativerowsout.m "$W/tools/"
run() {   # <NativeEmbed.h> <out> -> 0 when it builds and every check passes
  cp "$1" "$W/common/NativeEmbed.h"
  printf '#import <UIKit/UIKit.h>\n@implementation UIViewController\n@end\n' > "$W/vc.m"
  clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-undeclared-selector -I"$W/inc" -framework Foundation -o "$2" "$W/tools/test-nativerowsout.m" "$W/vc.m" 2> "$W/cc.txt" || { cat "$W/cc.txt"; return 2; }
  "$2" 2> /dev/null
}
run ../common/NativeEmbed.h "$W/t" || exit 1
N=../macsettings/NativeRows.x
wiring() {   # <NativeRows.x> -> 0 when the names and the places are there
  grep -q '"KeyboardController"\]) return MSKeyboardAttached() ? @\[@"Hardware Keyboard", @"HardwareKeyboard"\] : nil;' "$1" \
    && grep -q '"AccessibilitySettingsController"\]) return MSPointerDeviceAttached() ? @\[@"POINTER_CONTROL"\] : nil;' "$1" \
    && grep -q '"PSGGeneralController"\]) return MSPointerDeviceAttached() ? @\[@"POINTERS"\] : nil;' "$1" \
    && grep -q 'return uikit == 1 || (MSBD_NATIVE18_HIDE_SHIPPED && MSInSidebar18());' "$1" && grep -q '^#define MSBD_NATIVE18_HIDE_SHIPPED 1$' "$1" \
    && [ "$(grep -c 'if (h.count) MSNEHideRows((UIViewController \*)self, h);' "$1")" = 2 ]
}
if wiring "$N"; then echo "ok    NativeRows.x: the three rows by name, on 18 only while ours are in the sidebar"; else echo "FAIL  NativeRows.x: the rows' names or places"; fails=1; fi
mutant() {   # <label> <header|rows> <perl -0pe expression>
  local f=../common/NativeEmbed.h; [ "$2" = rows ] && f=$N
  perl -0pe "$3" "$f" > "$W/m"
  if cmp -s "$f" "$W/m"; then echo "FAIL  made-to-fail '$1' changed nothing"; fails=1; return; fi
  if [ "$2" = rows ]; then if wiring "$W/m"; then echo "FAIL  made-to-fail '$1' was not caught"; fails=1; else echo "ok    made-to-fail '$1' caught"; fi; return; fi
  run "$W/m" "$W/mt" > "$W/out.txt"; case $? in 0) echo "FAIL  made-to-fail '$1' was not caught"; fails=1;; 2) echo "FAIL  made-to-fail '$1' does not build"; cat "$W/out.txt"; fails=1;; *) echo "ok    made-to-fail '$1' caught";; esac
}
mutant "the old row taken for the page's"  header 's/ == NSNotFound;\n\}/ == NSNotFound \&\& 0;\n}/'
mutant "built anew for ever"               header 's/if \(s && !again && /if (s \&\& /; s/again = YES;/(void)again;/'
mutant "built anew every time"             header 's/ && MSNERowIsOld\(list, s\)\)/)/'
mutant "the row not looked up again"       header 's/(again = NO; \}\n).*?\n/$1/'
mutant "never again after one page"        header 's/\@finally \{ again = NO; \}/\@finally { }/'
mutant "a page that throws not held"       header 's/\@catch \(NSException \*e\) \{\}\n    \}\n\}/\@finally {}\n    }\n}/'
mutant "the keyboard row by one name"      rows   's/, \@"HardwareKeyboard"\]/]/'
mutant "on 18 also when ours are not there" rows  's/ && MSInSidebar18\(\)\)/)/'
[ $fails = 0 ] && echo "test-nativerowsout: ALL PASSED" || exit 1
