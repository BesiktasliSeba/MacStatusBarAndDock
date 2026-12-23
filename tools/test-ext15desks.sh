#!/bin/bash
# test-ext15desks.sh: the external display's own desktops on iPadOS 15 (common/TVDesks.h, statusbar/Ext15Desks.h, Ext15Overview.h). The rules run on the
# Mac (test-ext15desks.m), then the places that must use them are looked at, then made-to-fail copies, each must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
one() { clang -fobjc-arc -Wall -Wextra -Wno-unused-function -Wno-unused-parameter -Werror -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" test-ext15desks.m 2> "$1/cc.txt" || { cat "$1/cc.txt"; return 99; }; "$1/t"; }
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
before() { local a b; a=$(grep -nF -m1 -- "$2" <<< "$1" | cut -d: -f1); b=$(grep -nF -m1 -- "$3" <<< "$1" | cut -d: -f1); [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; }
sites() {   # E Ext15Desktop.m, D Ext15Desks.h, O Ext15Overview.h, R Ext15Records.h, S MSBDMacSwitcher.m, H Ext15OwnWindows.h, N MSBDNativeWindowDisplay.h
  local E=$1 D=$2 O=$3 R=$4 S=$5 H=$6 N=$7 B f n bad=0
  site() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; bad=1; fi; }
  has() { grep -qF -- "$1" <<< "$B"; }
  B=$(fn "$D" 'static void XDeskAway('); before "$B" 'XPictureTake(a);' 'a.box.hidden = YES;' && before "$B" 'a.box.hidden = YES;' 'XTVSceneFollows(a, bundle, YES);'; site "away: its picture first, then hidden, then its app rests" $?
  B=$(fn "$D" 'static void XDeskForward('); before "$B" 'XTVSceneFollows(a, bundle, NO);' 'a.box.hidden = NO;' && has 'if (a.minimized || a.leaving) return;'; site "back: its app first, and one in the Dock stays there" $?
  B=$(fn "$D" 'BOOL MSBExt15DeskSwipe(int phase, CGPoint tr) {'); before "$B" 'gSwipeFrom = XPagesWhere(NULL);' '        XPagesHeld();' && before "$B" '        XPagesHeld();' 'XPageAt(p, at);'; site "a second swipe takes a row that still slides" $?
  B=$(fn "$D" 'static void XPictureTake('); has '[v addSubview:shot];' && has 'a.picture = v;'; site "the kept picture keeps its view" $?
  B=$(fn "$D" 'static void XDesksParts('); has 'if (!up) { XPagesEnd(); return; }' && has 'MSBDTVDesksRead(' && has 'gTVBuiltKey ?: XTVDisplayKey()'; site "a lock and an unplug end a slide, a display has its own desktops" $?
  B=$(fn "$D" 'static BOOL XDeskRemove('); has 'if (!MSBDTVDeskCanGo(gTVDesks, desk)) return NO;' && before "$B" 'MSBDTVDeskAfter(gTVApps[b].desk, desk)' 'gTVDesks = MSBDTVDesksWithout('; site "removed: every window has a desktop" $?
  B=$(fn "$D" 'BOOL MSBExt15DeskArrows(void) {'); has 'gOnTV &&' && has '!gTVLocked' && has 'gTVDesks.count > 1'; site "the keys and the swipe: only with the pointer there, and two desktops" $?
  B=$(fn "$E" 'static MSBExt15TVApp *XFrontTVApp(void) {'); has 'gTVApps[k].desk == gTVDesks.now'; site "the front window is one of the shown desktop" $?
  B=$(fn "$E" 'static void XDesktopParts(BOOL up, NSString *why) {'); before "$B" 'XOverviewParts(up, why);' 'XDesksParts(up, why);'; site "the overview goes before the desktops" $?
  B=$(fn "$E" 'static BOOL XTVBringBack(NSString *bundle) {   //'); before "$B" 'XOverviewEnd(' 'XDeskBring(on);' && before "$B" 'XDeskBring(on);' 'BOOL wasHidden'; site "a window on another desktop comes here from the Dock" $?
  B=$(fn "$R" 'static NSArray<NSDictionary *> *XTVRecords(void) {'); has '(a.box.hidden && a.desk == gTVDesks.now)' && has 'MSBDTVRecordOnDesk('; site "stored: on its desktop, not in the Dock" $?
  B=$(fn "$R" 'static void XTVArrived('); has 'MSBDTVDeskIn(MSBDTVRecordDesk(r), gTVDesks.count)' && has 'if (a.desk != gTVDesks.now) a.box.hidden = YES;'; site "back on its desktop, on one that is there" $?
  B=$(fn "$O" 'static void XOvClick('); has 'if (spot == kOvNew) spot = XDeskAdd();' && has 'XOvLeave(spot, why)'; site "\"+\" makes a desktop and goes there" $?
  B=$(fn "$O" 'static void XOvDrop('); has 'int desk = spot == kOvNew ? XDeskAdd() : spot;' && has 'cancelled ? kOvNone'; site "let go on a desktop or on \"+\"; a press that was cancelled moves nothing" $?
  B=$(fn "$S" 'static int DMMSWKeysWanted(void) {'); has 'if (DM_EXT15 && MSBExt15DeskArrows()) return 2;'; site "the iPad offers Control-Left and Control-Right for them" $?
  B=$(fn "$S" 'static void DMMSWGEnd('); before "$B" 'MSBExt15DeskSwipe(2,' 'inside = gMSWTrackEnding = YES;'; site "a swipe they followed changes nothing on the iPad" $?
  [ "$(awk '/^#if/ { n++; if (/MSBD_EXT15/) at = n } /^#endif/ { if (at == n) at = 0; n-- } /MSBExt15Desk(Arrows|Step|Swipe|Strip)\(/ && !at { print }' "$S" | wc -l)" -eq 0 ]; site "nothing of it outside the build switch" $?
  # our own windows (Finder, TextEdit, Activity Monitor), the desktop's icons and its notes
  n=0; for f in 'static void XDesksSettle(' 'static void XPagesHeld(' 'static void XPageAt(' 'static MSBExt15Page *XPageUp(' 'static MSBExt15Page *XPageBeside(' 'static void XPagesEnd(' 'static void XDeskGo('; do
    B=$(fn "$D" "$f"); has 'in XOwnOn(' || n=1; done; site "ours: put away, slid and brought back with their desktop" $n
  B=$(fn "$D" 'static BOOL XDeskRemove('); before "$B" 'h.desk = MSBDTVDeskAfter(h.desk, desk);' 'gTVDesks = MSBDTVDesksWithout('; site "ours: none is lost with a desktop that is removed" $?
  B=$(fn "$D" 'static void XOwnAway('); before "$B" 'snapshotViewAfterScreenUpdates:NO]' 'h.hidden = YES;' && has 'h.transform = XOwnRest();'; site "ours: its picture first, then hidden, at its own size" $?
  B=$(fn "$D" 'static void XDeskFocus('); before "$B" 'if (XOwnHere(active))' 'if (active) MSBDDisplayWinStepBack(' && has 'MSBDDisplayWinActivate(own)' && has 'XTVFocusNext(' && B=$(fn "$D" 'static void XDeskGo(') && has 'XDeskFocus();'; site "ours: the keys go to the desktop that came" $?
  B=$(fn "$D" 'static void XPagesUp('); has 'aboveSubview:floor]' && B=$(fn "$D" 'static void XPageWall(') && has 'XIconsCopy()' && B=$(fn "$D" 'static void XPageDown(') && has 'MSBExt15PortalLetGo(p.icons)'; site "the icons and notes slide with each desktop" $?
  B=$(fn "$O" 'static void XOvOpen('); has '[back addSubview:XWallCopy()]' && has '[gTVRoot insertSubview:back aboveSubview:floor]' && before "$B" 'MSBDDisplayDesktopClick(CGPointZero, 0, NO);' 'gOverviewUp = YES;'; site "the icons and notes are under the overview's wallpaper, and no name is typed there any more" $?
  B=$(fn "$O" 'static void XOvPlaces('); has 'in gTVRoot.subviews' && has 'XOwnOf(box)' && has 'MSBDDisplayWinIn(own, NULL, &title)'; site "ours: a tile each in the overview, with its title" $?
  B=$(fn "$O" 'static void XOvFill('); has 'XIconsCopy()' && has 'XOvOwnCard(own)' && has 'XOwnRest()'; site "ours, the icons and notes are in the strip's desktops" $?
  B=$(fn "$O" 'static void XOvClose('); has 't.box.transform = XOwnRest();' && has 'MSBDDisplayWinActivate(pick.box);'; site "ours: back at its own size, and the one that was picked has the keys" $?
  B=$(fn "$O" 'static void XOvDrop('); has 'own.desk = desk;' && has 'XOwnAway(own)' && has 'CGRect held = gOvShadow.frame;'; site "ours: dragged onto a desktop, it goes there" $?
  B=$(fn "$H" 'UIView *MSBExt15OwnWindowHolder(void) {'); before "$B" 'XOverviewEnd(' 'alloc] initWithFrame' && has 'h.desk = gTVDesks.now;' && B=$(fn "$H" 'void MSBExt15OwnWindowFront(') && has 'XOwnBring('; site "ours: opens on the desktop that is shown, and comes there when it is asked for" $?
  B=$(fn "$H" 'static BOOL XOwnWindowsTake('); before "$B" 'XDeskModKey(event);' 'if (kind == XLayerKey && gOverviewUp) return NO;' && before "$B" 'if (kind == XLayerKey && gOverviewUp) return NO;' 'MSBDDisplayWinKey('; site "ours: no key reaches one behind the overview" $?
  [ "$(grep -c 'MSBExt15OwnWindowHere(DWHolder(' "$N")" -eq 4 ]; site "ours: the next one, and Finder from the Dock, are of the desktop that is shown" $?
  return $bad
}
E=../statusbar/Ext15Desktop.m; D=../statusbar/Ext15Desks.h; O=../statusbar/Ext15Overview.h; R=../statusbar/Ext15Records.h; S=../statusbar/MSBDMacSwitcher.m; H=../statusbar/Ext15OwnWindows.h; N=../statusbar/MSBDNativeWindowDisplay.h
mkdir "$W/real"; cp ../common/TVDesks.h ../common/TVWindowRecords.h "$W/real/"; one "$W/real" || rc=1
LOUD=1 sites "$E" "$D" "$O" "$R" "$S" "$H" "$N" || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {   # $2 the header, $3 the change
  local d="$W/m$((++k))"; mkdir "$d"; cp ../common/TVDesks.h ../common/TVWindowRecords.h "$d/"; perl -0777 -i -pe "$3" "$d/$2"
  cmp -s "$d/$2" "../common/$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  one "$d" > "$d/out" 2>&1; local r=$?
  if [ $r = 99 ]; then echo "FAIL  made-to-fail copy \"$1\": did not build"; cat "$d/out"; rc=1; elif [ $r = 0 ]; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mts() {   # $2 which file (E D O R S H N), $3 the change
  local d="$W/m$((++k))" f=${!2} e=$E d2=$D o=$O r=$R s=$S h=$H n=$N; perl -0777 -pe "$3" "$f" > "$d"
  cmp -s "$d" "$f" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  case $2 in E) e=$d;; D) d2=$d;; O) o=$d;; R) r=$d;; S) s=$d;; H) h=$d;; N) n=$d;; esac
  LOUD= sites "$e" "$d2" "$o" "$r" "$s" "$h" "$n" && { echo "FAIL  not caught: $1"; rc=1; } || echo "PASS  caught: $1"
}
mtf "Desktop 1 can go" TVDesks.h 's/return desk > 0 && desk < d\.count;/return desk < d.count;/'
mtf "a removed desktop takes its windows with it" TVDesks.h 's/desk >= removed && desk > 0/desk > removed \&\& desk > 0/'
mtf "the row goes on past the last desktop" TVDesks.h 's/\(way < 0 \? left : right\) \? 1\.0 : 0\.0/1 ? 1.0 : 0.0/'
mtf "one desktop is stored too" TVDesks.h 's/if \(d\.count > 1\) all\[display\]/all[display]/'
mtf "another display has the same" TVDesks.h 's/display\.length \? stored\[display\] : nil/display.length ? [stored allValues].firstObject : nil/'
mtf "a respring puts every window on the first one" TVWindowRecords.h 's/, MSBDTVRecordDesk\(e\)\) atIndex:0\]/, 0) atIndex:0]/'
mts "the app rests before its picture is taken" D 's/(    if \(!a\.minimized && !a\.box\.hidden\) XPictureTake\(a\);\n)(.*?XTVSceneFollows\(a, bundle, YES\);\n)/$2$1/s'
mts "the old slide goes on under the fingers" D 's/        XPagesHeld\(\);\n//'
mts "a slide outlives the lock" D 's/if \(!up\) \{ XPagesEnd\(\); return; \}/if (!up) return;/'
mts "the iPad's keys change the display" D 's/return gOnTV && gTVWindow/return gTVWindow/'
mts "a window of another desktop is the front one" E 's/ && gTVApps\[k\]\.desk == gTVDesks\.now\)/)/'
mts "a window on another desktop counts as in the Dock" R 's/\(a\.box\.hidden && a\.desk == gTVDesks\.now\)/a.box.hidden/'
mts "every window comes up on the shown desktop" R 's/    if \(a\.desk != gTVDesks\.now\) a\.box\.hidden = YES;[^\n]*\n//'
mts "a cancelled press moves a window" O 's/cancelled \? kOvNone : //'
mts "the iPad's apps change under a swipe there" S 's/inside = gMSWTrackEnding = YES;/inside = YES;/'
mtf "one of ours lands beside its tile" TVDesks.h 's/ - o\.s \* \(in\.origin\.x \+ in\.size\.width \/ 2 - box\.width \/ 2\)//'
mts "a Finder window stays when its desktop goes" D 's/    for \(MSBExt15OwnHolder \*h in XOwnOn\(-1\)\) \{ if \(h\.desk != gTVDesks\.now\)[^\n]*\n//'
mts "a Finder window is lost with its desktop" D 's/    for \(MSBExt15OwnHolder \*h in XOwnOn\(-1\)\) h\.desk = MSBDTVDeskAfter\(h\.desk, desk\);\n//'
mts "the keys stay with a window that is not to be seen" D 's/XDesksWrite\(\); XDeskFocus\(\);/XDesksWrite();/'
mts "the icons stand still over the desktops that slide" D 's/ aboveSubview:floor\]/ aboveSubview:gTVWallView]/'
mts "the icons lie over the overview" O 's/ aboveSubview:floor\]/ aboveSubview:gTVWallView]/'
mts "a name is typed on under the overview" O 's/    MSBDDisplayDesktopClick\(CGPointZero, 0, NO\);[^\n]*\n//'
mts "a Finder window has no tile" O 's/\(own, NULL, &title\)/(own, NULL, NULL)/'
mts "a Finder window that was picked has no keys" O 's/    if \(pick && XOwnOf\(pick\.box\)[^\n]*\n//'
mts "a Finder window keeps the tile'\''s size" O 's/if \(XOwnOf\(t\.box\)\) t\.box\.transform = XOwnRest\(\); else //'
mts "a Finder window opens on Desktop 1" H 's/ h\.desk = gTVDesks\.now;//'
mts "a file that is open on another desktop does not come" H 's/    XOwnBring\([^\n]*\n//'
mts "Command-W closes a window behind the overview" H 's/    if \(kind == XLayerKey && gOverviewUp\) return NO;[^\n]*\n//'
mts "the Dock brings a Finder window that is not to be seen" N 's/ && MSBExt15OwnWindowHere\(DWHolder\(w\)\)\) return w;/) return w;/'
[ $rc = 0 ] && echo "test-ext15desks.sh: all pass" || echo "test-ext15desks.sh: FAILED"
exit $rc
