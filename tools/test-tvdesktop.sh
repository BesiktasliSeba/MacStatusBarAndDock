#!/bin/bash
# FEATURE: ext15-desktop-icons
# Mac test of the desktop's icons and sticky notes on an external display (common/TVDesktopRule.h, test-tvdesktop.m): which desktop shows an
# icon (exactly one at a time), what a display keeps of its own (never the iPad drive's first place), a new item made on a display, a sticky
# note that lives on its display only, the record's key in the displays' store, and that the notes' store of the releases before keeps a
# note's display through a read and a write. Then the wiring by text (statusbar/MSBDDesktopDisplay.h: the iPad's own places are never written
# from a display's desktop). Copies of the header and of that file made to fail, each of which the same checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Wno-unused-function -I../common -framework Foundation -framework CoreGraphics"
$CC -o "$W/t" test-tvdesktop.m
"$W/t"
fails=0
# Made to fail: one rule broken in a copy of the header; the checks must say FAIL.
mut() {   # mut NAME 'sed expression'
  sed "$2" ../common/TVDesktopRule.h > "$W/TVDesktopRule-$1.h"
  if cmp -s ../common/TVDesktopRule.h "$W/TVDesktopRule-$1.h"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if ! $CC -DTVDESK_HEADER="\"$W/TVDesktopRule-$1.h\"" -o "$W/t-$1" test-tvdesktop.m 2> "$W/cc-$1.txt"; then echo "FAIL  made to fail ($1): the copy does not build"; head -3 "$W/cc-$1.txt"; fails=1; return; fi
  if "$W/t-$1" > "$W/out-$1.txt" 2>&1; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/out-$1.txt") check(s))"; fi
}
mut ipad-keeps-away-items 's|return !(owned \&\& ownerUp);|return !owned;|'
mut note-falls-back-to-ipad 's|return MSBDTVDeskHas(viewer) \&\& strcmp(noteDisplay, viewer) == 0;|return !MSBDTVDeskHas(viewer) \|\| strcmp(noteDisplay, viewer) == 0;|'
mut drive-first-place-kept 's|return name\[0\] == ./. ? (movedByHand ? 1 : 0) :|return name[0] == 47 ? 1 :|'
mut record-as-an-override 's|snprintf(out, n, "%s/%s", display, MSBD_TVDESK_RECORD);|snprintf(out, n, "%s/disp/%s", display, MSBD_TVDESK_RECORD);|'
mut drives-owned 's|return MSBDTVDeskHas(name) \&\& name\[0\] != ./. \&\& !strchr(name, ./.) \&\& |return MSBDTVDeskHas(name) \&\& |'
mut ipad-forgets-what-a-display-has 's|return !listed \&\& !MSBDTVDeskHas(owner);|return !listed;|'
mut claim-forever 's|now - madeAt <= MSBD_TVDESK_CLAIM_TIME \&\& ||'
# The wiring (text): the display's desktop keeps its places in the displays' store and never writes the iPad's own record; every line of it in the
# desktop's own source is inside the build switch.
DD=../statusbar/MSBDDesktopDisplay.h; DN=../statusbar/MSBDDesktopNotes.m
wire() {   # wire FILE: the checks on the display desktop's file (the real one, or a copy made to fail); prints FAIL lines, returns 1 on any
  local f="$1" bad=0
  grep -q -e 'kDesktopDomain' -e 'CFSTR("places")' -e 'CFSTR("hiddenNames")' "$f" && { echo "FAIL  wiring: the display's desktop names the iPad's own record"; bad=1; }
  [ "$(grep -c 'CFPreferencesSetValue' "$f")" = 1 ] && grep 'CFPreferencesSetValue' "$f" | grep -q 'CFSTR(MSBD_DISP_DOMAIN)' || { echo "FAIL  wiring: one write, into the displays' store"; bad=1; }
  awk '/^@implementation DMDisplayDesktop/{f=1} f && /^@end/{exit} f' "$f" > "$W/impl.txt"
  grep -q '^- (void)dm_savePlaces {' "$W/impl.txt" || { echo "FAIL  wiring: the display's desktop saves its places its own way"; bad=1; }
  grep -q '^- (void)dm_saveNames {' "$W/impl.txt" || { echo "FAIL  wiring: the display's desktop saves its hidden names its own way"; bad=1; }
  grep -q '^- (NSArray<NSDictionary \*> \*)dm_noteOwn {' "$W/impl.txt" && grep -q 'MSBDTVDeskNoteOn(e, _displayKey)' "$W/impl.txt" || { echo "FAIL  wiring: the display's desktop shows only the notes that name it"; bad=1; }
  grep -q 'e\[@MSBD_TVDESK_NOTE_KEY\] = _displayKey' "$W/impl.txt" || { echo "FAIL  wiring: a note made on a display names that display"; bad=1; }
  grep -q 'MSBDTVDeskItemShows(owner.UTF8String, ownerUp, forDisplay ? up.UTF8String : NULL)' "$f" || { echo "FAIL  wiring: which desktop shows an icon is the rule's answer"; bad=1; }
  # (the iPad's desktop can come up after the display's -- a start with the display connected: its fields are read only when there is one)
  awk '/^- \(void\)dm_measure \{/{f=1} f{print} f && /^}/{exit}' "$W/impl.txt" > "$W/measure.txt"
  grep -q 'if (ipad == (DMDesktop \*)self) ipad = nil;' "$W/measure.txt" && [ "$(grep -o 'ipad->' "$W/measure.txt" | wc -l)" -eq "$(grep -o 'ipad ? ipad->' "$W/measure.txt" | wc -l)" ] \
    && grep -q 'setWithArray:(ipad ? \[ipad->_items valueForKey:@"name"\] : nil) ?: @\[\]\];$' "$f" || { echo "FAIL  wiring: the iPad's desktop is read only when there is one"; bad=1; }
  return $bad
}
wire "$DD" && echo "PASS  wiring: the display's desktop keeps its own record (6 checks)" || fails=1
# ... and in the desktop's own source: asked first in a listing, and every line of it inside "#if MSBD_EXT15" (never in its #else).
awk '/^- \(void\)dm_setItems:/{f=1; next} f{print; n++} n>=3{exit}' "$DN" | tr -d '\n' | grep -q '#if MSBD_EXT15.*if (DM_DISPDESK) items = MSBDDisplayDesktopLeaveOut(self, items, inodes);.*#endif' \
  && echo "PASS  wiring: a listing asks the rule before anything else" || { echo "FAIL  wiring: a listing asks the rule before anything else"; fails=1; }
out=$(awk '/^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#else/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
  /MSBDDisplayDesktop|gDDTyping|dm_noteOwn([^A-Za-z]|$)|dm_noteStampNew|dm_clickOn|TVDeskNote/ { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; for (i = 1; i <= n; i++) if (st[i] == 2) ok = 0; if (!ok) print NR ": " $0 }' "$DN")
[ -z "$out" ] && echo "PASS  wiring: every line of it in the desktop's source is inside the build switch" || { echo "FAIL  wiring: outside the build switch:"; echo "$out" | cut -c1-160; fails=1; }
[ "$(grep -c '^#include "MSBDDesktopDisplay.h"' "$DN")" = 1 ] && echo "PASS  wiring: included once" || { echo "FAIL  wiring: included once"; fails=1; }
# The iPad's record keeps the place and the Hide Name of an icon that is on a display: asked before it forgets, and not only while the feature runs
# (no switch asked there: its records are read only once a display had an icon). A rename on the display takes both along.
keepwire() {   # keepwire DESKTOPSOURCE DISPLAYDESKTOP: prints FAIL lines, returns 1 on any
  local bad=0
  awk '/^- \(void\)dm_savePlaces \{$/{f=1} f{print} f && /^}/{exit}' "$1" > "$W/kw-save.txt"
  grep -B3 '^            if (_items && !\[names containsObject:n\]) \[_places removeObjectForKey:n\];$' "$W/kw-save.txt" | tr -d '\n' | grep -q '^#if MSBD_EXT15            if (MSBDDisplayDesktopHas(n)) continue;.*#endif' \
    || { echo "FAIL  kept: the iPad's places forget an icon that is on a display"; bad=1; }
  awk '/^- \(void\)dm_setItems:/{f=1} f{print} f && /^}/{exit}' "$1" > "$W/kw-items.txt"
  awk '/MSBDDisplayDesktopHiddenKept\(self, _hiddenNames, volHidden\);/{a=NR} /DMNamesHiddenFollowListing\(/{b=NR} /for \(NSString \*hk in volHidden\) \[_hiddenNames addObject:hk\];/{c=NR} END{exit !(a && b && c && a < b && b < c)}' "$W/kw-items.txt" \
    || { echo "FAIL  kept: the iPad's Hide Name forgets an icon that is on a display"; bad=1; }
  awk '/^static NSArray<DMFinderItem \*> \*MSBDDisplayDesktopLeaveOut\(/{f=1} f{print} f && /^}/{exit}' "$2" > "$W/kw-leave.txt"
  grep -q 'ipad->_places\[it.name\] = ipad->_places\[old\];' "$W/kw-leave.txt" && grep -q 'if (ipadPlace) \[ipad dm_savePlaces\];' "$W/kw-leave.txt" && grep -q 'if (ipadName) \[ipad dm_saveNames\];' "$W/kw-leave.txt" \
    || { echo "FAIL  kept: a rename on the display loses the icon's place on the iPad"; bad=1; }
  return $bad
}
keepwire "$DN" "$DD" && echo "PASS  wiring: the iPad keeps the place and the Hide Name of an icon that is on a display (3 checks)" || fails=1
kmut() {   # kmut NAME WHICH(1 the desktop's source, 2 the display's desktop) 'sed expression'
  local n="$DN" d="$DD" src
  if [ "$2" = 1 ]; then src="$DN"; n="$W/km-$1"; else src="$DD"; d="$W/km-$1"; fi
  sed "$3" "$src" > "$W/km-$1"
  if cmp -s "$src" "$W/km-$1"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if keepwire "$n" "$d" > "$W/kout-$1.txt"; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/kout-$1.txt") check(s))"; fi
}
kmut place-forgotten 1 's|^            if (MSBDDisplayDesktopHas(n)) continue;.*$||'
kmut hide-name-forgotten 1 's|^    MSBDDisplayDesktopHiddenKept(self, _hiddenNames, volHidden);.*$||'
kmut place-lost-in-a-rename 2 's|^        if (ipadPlace) \[ipad dm_savePlaces\];$||'
# A note that lives on a display is hidden on the iPad whenever it names one, so its row in the iPad's menu is asked for as unconditionally, and that
# row needs no display's desktop.
reachwire() {   # reachwire DESKTOPSOURCE DISPLAYDESKTOP: prints FAIL lines, returns 1 on any
  local bad=0
  grep -q '^    MSBDDisplayDesktopMenuRows(self, v, ' "$1" || { echo "FAIL  reached: the iPad's menu row for notes on other displays depends on the feature running"; bad=1; }
  awk '/^static void MSBDDisplayDesktopMenuRows\(DMDesktop \*asks, /{f=1} f{print} f && /^}/{exit}' "$2" > "$W/rw-rows.txt"
  grep -qF '    if (asks != gDesktop || !DMStickyShown()) return;' "$W/rw-rows.txt" && ! grep -q -e '^    if (!dd) return;' -e 'DM_EXT15' -e 'DM_DISPDESK' "$W/rw-rows.txt" && grep -qF 'if (!MSBDTVDeskNoteElsewhere(MSBDTVDeskNoteDisplay(e).UTF8String)) continue;' "$W/rw-rows.txt" \
    || { echo "FAIL  reached: the notes' rows need a display's desktop, or list a note of the iPad's"; bad=1; }
  return $bad
}
reachwire "$DN" "$DD" && echo "PASS  wiring: a note on a display is reached from the iPad whether or not the feature runs (2 checks)" || fails=1
rmut() {   # rmut NAME WHICH(1 the desktop's source, 2 the display's desktop) 'sed expression'
  local n="$DN" d="$DD" src
  if [ "$2" = 1 ]; then src="$DN"; n="$W/rm-$1"; else src="$DD"; d="$W/rm-$1"; fi
  sed "$3" "$src" > "$W/rm-$1"
  if cmp -s "$src" "$W/rm-$1"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if reachwire "$n" "$d" > "$W/rout-$1.txt"; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/rout-$1.txt") check(s))"; fi
}
rmut note-row-only-while-it-runs 1 's|^    MSBDDisplayDesktopMenuRows(self, v, |    if (DM_DISPDESK) MSBDDisplayDesktopMenuRows(self, v, |'
rmut note-row-needs-the-display 2 's|^    if (asks != gDesktop .. !DMStickyShown()) return;$|    if (!dd) return;|'
# The display's bar has a View title while its desktop is up: the iPad's rule line is as it was, the display's line follows it inside the build
# switch, the opener goes to the desktop's View menu for a title on a display, and the bars are told when that desktop comes and goes.
BL=../statusbar/MSBDBarLayout.x; AM=../statusbar/MSBDAppMenusHost.x
viewwire() {   # viewwire BARLAYOUT APPMENUS DISPLAYDESKTOP: prints FAIL lines, returns 1 on any
  local bad=0
  awk '/^    BOOL desktopView = /{f=1} f{print; n++} n>=4{exit}' "$1" > "$W/vw-bar.txt"
  sed -n 1p "$W/vw-bar.txt" | grep -q '^    BOOL desktopView = !barTV && gFinderOn && !finderTitles && !frontApp && !DMNativeActiveApp() && appRight > 0;' || { echo "FAIL  view title: the iPad's own rule line is changed"; bad=1; }
  sed -n 2,4p "$W/vw-bar.txt" | tr -d '\n' | grep -q '^#if MSBD_EXT15    if (DM_DISPDESK && barTV && gFinderOn && !frontApp && appRight > 0 && !tvOwn && MSBDDisplayDesktopViewTitle()) desktopView = YES;.*#endif$' || { echo "FAIL  view title: the display's line is not the three lines after the iPad's"; bad=1; }
  # (the name on that display's bar: the line after the iPad's own, inside the build switch; the iPad's line as it was)
  grep -A3 '^    NSString \*appName = frontApp ? (\[frontApp displayName\] ?: \[frontApp bundleIdentifier\]) : MSBDShownOwnApp((barTV ? nil : DMNativeActiveAppName()) ?: @"Finder");$' "$1" | tr -d '\n' \
    | grep -q '#if MSBD_EXT15    NSString \*tvOwn = DM_DISPDESK && barTV && !frontApp && MSBDDeskIsView(fg) ? MSBDDisplayWinActiveName() : nil;.*    if (tvOwn) appName = MSBDShownOwnApp(tvOwn);' || { echo "FAIL  view title: the name on the display's bar is not the lines after the iPad's own name line"; bad=1; }
  awk '/^MSBD_MENU_BAR_SHARED void DMOpenFinderViewMenu\(UIButton \*btn\) \{/{f=1; next} f{print; n++} n>=4{exit}' "$2" > "$W/vw-open.txt"
  sed -n 1p "$W/vw-open.txt" | grep -q '^    if (DMTitleTapWithMenuOpen(btn)) return;$' || { echo "FAIL  view title: the opener's first line is changed"; bad=1; }
  sed -n 2,4p "$W/vw-open.txt" | tr -d '\n' | grep -q '^#if MSBD_EXT15    if (DM_DISPDESK && MSBDDeskIsView(btn)) { DMFinderDesktopViewMenuOpen(btn); return; }.*#endif$' || { echo "FAIL  view title: a title on a display does not open its desktop's View menu"; bad=1; }
  awk '/^MSBD_INTERNAL void MSBDDisplayDesktopUp\(UIView \*host, NSString \*display, CGRect area\) \{/{f=1} f{print} f && /^}/{exit}' "$3" | grep -q '^    DDBarSay();$' \
    && grep -q '^MSBD_INTERNAL void MSBDDisplayDesktopDown(NSString \*why) { gDDHost = nil; DDSync(why ?: @"the display.s desktop went"); DDBarSay(); }$' "$3" \
    || { echo "FAIL  view title: the bars are not told when the display's desktop comes and goes"; bad=1; }
  grep -q '^MSBD_INTERNAL BOOL MSBDDisplayDesktopViewTitle(void) { return gDDHost.window != nil && gDDKey != nil; }$' "$3" || { echo "FAIL  view title: asked of something else than the display's place for a desktop"; bad=1; }
  [ "$(grep -c 'MSBDCoreNativeMenuBarChanged();' "$3")" = 1 ] && grep -q '^    if (now == said) return;$' "$3" || { echo "FAIL  view title: the bars are told only when it changes"; bad=1; }
  # (Show Desktop Icons off: no desktop object there, and the menu's rows are still that display's)
  awk '/^static BOOL MSBDDisplayDesktopViewMenu\(BOOL \*hasItems\) \{/{f=1} f{print} f && /^}/{exit}' "$3" > "$W/vw-menu.txt"
  grep -q '^    if (!gDDViewMenu) return NO;$' "$W/vw-menu.txt" && grep -q '^    if (dd) for (DMDesktopItemView \*v in dd->_views.allValues)' "$W/vw-menu.txt" || { echo "FAIL  view title: the menu reads a desktop that is not there, or is the iPad's while the icons are off"; bad=1; }
  return $bad
}
viewwire "$BL" "$AM" "$DD" && echo "PASS  wiring: a View title on the display's bar while it has a place for its desktop, and the name of our active window there (9 checks)" || fails=1
vmut() {   # vmut NAME WHICH(1 bar, 2 opener, 3 desktop) 'sed expression'
  local b="$BL" m="$AM" d="$DD" src
  case "$2" in 1) src="$BL"; b="$W/vm-$1";; 2) src="$AM"; m="$W/vm-$1";; *) src="$DD"; d="$W/vm-$1";; esac
  sed "$3" "$src" > "$W/vm-$1"
  if cmp -s "$src" "$W/vm-$1"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if viewwire "$b" "$m" "$d" > "$W/vout-$1.txt"; then echo "FAIL  made to fail ($1): every check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/vout-$1.txt") check(s))"; fi
}
vmut view-title-on-every-display-bar 1 's|    BOOL desktopView = !barTV \&\& gFinderOn|    BOOL desktopView = gFinderOn|'
vmut name-on-the-ipads-bar 1 's|NSString \*tvOwn = DM_DISPDESK \&\& barTV \&\& !frontApp \&\& MSBDDeskIsView(fg) ? MSBDDisplayWinActiveName() : nil;|NSString *tvOwn = MSBDDisplayWinActiveName();|'
vmut view-title-without-the-switch 1 's|if (DM_DISPDESK \&\& barTV \&\& gFinderOn|if (barTV \&\& gFinderOn|'
vmut finder-view-menu-on-the-display 2 's|if (DM_DISPDESK \&\& MSBDDeskIsView(btn)) { DMFinderDesktopViewMenuOpen(btn); return; }|if (DM_DISPDESK \&\& MSBDDeskIsView(btn)) { }|'
vmut bars-not-told 3 's|^    DDBarSay();$||'
vmut bars-told-every-time 3 's|^    if (now == said) return;$||'
vmut no-desktop-object-read 3 's|^    if (dd) for (DMDesktopItemView \*v in dd->_views.allValues)|    for (DMDesktopItemView *v in dd->_views.allValues)|'
# Made to fail: copies of the display desktop's file with one of these broken.
wmut() {   # wmut NAME 'sed expression'
  sed "$2" "$DD" > "$W/DD-$1.h"
  if cmp -s "$DD" "$W/DD-$1.h"; then echo "FAIL  made to fail ($1): the copy is not changed"; fails=1; return; fi
  if wire "$W/DD-$1.h" > "$W/wout-$1.txt"; then echo "FAIL  made to fail ($1): every wiring check still passes"; fails=1
  else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/wout-$1.txt") check(s))"; fi
}
wmut ipad-places-written 's|CFSTR(MSBD_DISP_DOMAIN), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);$|kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);|'
wmut places-saved-the-ipad-way 's|^- (void)dm_savePlaces {|- (void)dd_savePlacesOff {|'
wmut names-saved-the-ipad-way 's|^- (void)dm_saveNames {|- (void)dd_saveNamesOff {|'
wmut every-note-shown 's|if (MSBDTVDeskNoteOn(e, _displayKey)) \[mine addObject:e\];|[mine addObject:e];|'
wmut ipad-desktop-read-before-it-is-up 's|_font = (ipad ? ipad->_font : nil)|_font = (ipad != self ? ipad->_font : nil)|'
wmut new-note-names-no-display 's|e\[@MSBD_TVDESK_NOTE_KEY\] = _displayKey;||'
[ $fails = 0 ] && echo "test-tvdesktop: rules, wiring and made-to-fail copies pass" || { echo "test-tvdesktop: FAILED"; exit 1; }
