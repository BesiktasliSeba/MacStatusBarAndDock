#!/bin/bash
# test-soundkeys.sh: Calculator (a pasted number whose point groups thousands here; RPN: the stack kept, a pasted or recalled number lifts it), an app that plays
# through AVAudioPlayer without ever setting a volume, Esc on a Dock icon's menu after a Home Screen icon's, the backlight and volume keys (657). The real
# functions on stand-ins, then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/calc.c" <<'EOM'
#include "calc.h"
#include <stdio.h>
#include <string.h>
static int bad; static void ok(const char *w, int y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static const char *shown(calc *c) { static char b[96]; calc_copy(c, b, sizeof b); return b; }
static int pasted(calc *c, const char *t, const char *want) { return calc_paste(c, t) && !strcmp(shown(c), want); }
static void type(calc *c, const char *d) { for (; *d; d++) calc_key(c, *d == '.' ? CK_DOT : CK_0 + *d - '0'); }
static const char *st(calc *c, int i) { static char b[4][96]; static int k; k = (k + 1) & 3; b[k][0] = 0; if (i < calc_stack_count(c)) calc_stack_entry(c, i, b[k], 96, 30); return b[k]; }
int main(void) {
    calc *de = calc_new(), *us = calc_new(), *fr = calc_new(); calc_set_format(de, ".", ",", 1); calc_set_format(us, ",", ".", 1); calc_set_format(fr, "\xE2\x80\xAF", ",", 1);
    ok("the point groups here: 1.234 and 1.234.567 are thousands", pasted(de, "1.234", "1234") && pasted(de, "1.234.567,5", "1234567,5") && pasted(de, "-12.345", "-12345")); ok("... 3.14 is not: it is what its writer meant", pasted(de, "3.14", "3,14") && pasted(de, "0.5", "0,5") && pasted(de, "1234.5678", "1234,5678"));
    ok("the comma groups here: the same", pasted(us, "1,234.5", "1234.5") && pasted(us, "3,14", "3.14") && pasted(us, "1,234,567", "1234567")); ok("... a thin space, and what is no number", pasted(fr, "1\xE2\x80\xAF" "234,5", "1234,5") && !calc_paste(us, "abc") && !calc_paste(us, "1.2.3"));
    ok("grouped in twos, as in India: 1,00,000 is a hundred thousand (683)", pasted(us, "1,00,000", "100000") && pasted(us, "12,34,567.5", "1234567.5") && pasted(de, "1.00.000", "100000"));
    ok("... a zero alone, four digits or an exponent: the sign is the decimal one", pasted(de, "0.123", "0,123") && pasted(de, "-0.500", "-0,5") && pasted(de, "1234.567", "1234,567") && pasted(us, "0,125", "0.125"));
    ok("... both signs, the other way round than here: the last one is the decimal one", pasted(us, "1.234,56", "1234.56") && pasted(us, "1.234.567,89", "1234567.89") && pasted(de, "1,234.56", "1234,56"));
    ok("a full stop or a comma at the end is the sentence's: 12,34. is 12,34", pasted(de, "12,34.", "12,34") && pasted(us, "12.34,", "12.34") && pasted(us, "1.5, ", "1.5") && pasted(us, "3,14.\n", "3.14") && pasted(de, "5.", "5") && pasted(us, "1,234.", "1234") && pasted(de, "1.234,", "1234")); ok("... a full stop alone is no number", !calc_paste(us, ".") && !calc_paste(de, " , "));
    calc *c = calc_new(); calc_set_format(c, ",", ".", 0); calc_set_rpn(c, 1); type(c, "5"); calc_key(c, CK_EQ); type(c, "7"); calc_key(c, CK_ADD);   // 12 over the 0 that was shown; lifts
    calc_paste(c, "40"); ok("RPN: a pasted number lifts the result before it", !strcmp(shown(c), "40") && calc_stack_count(c) == 2 && !strcmp(st(c, 0), "12")); type(c, "2"); ok("... and the next digit does not write over it", !strcmp(shown(c), "2") && calc_stack_count(c) == 3 && !strcmp(st(c, 0), "40")); calc_key(c, CK_ADD); calc_key(c, CK_ADD); ok("... so the sum is right", !strcmp(shown(c), "54") && calc_stack_count(c) == 1);
    calc_key(c, CK_EQ); calc_paste(c, "3"); ok("after Enter it takes X's place, as a typed one", !strcmp(shown(c), "3") && calc_stack_count(c) == 2 && !strcmp(st(c, 0), "54")); int n = calc_tape_count(c); calc_tape_recall(c, n - 1); ok("a number from the tape: lifted too", calc_stack_count(c) == 3 && !strcmp(st(c, 0), "3"));
    char s[60000]; type(c, "1.25"); calc_save(c, s, sizeof s); calc *r = calc_new(); calc_set_format(r, ",", ".", 0); calc_restore(r, s); int k = calc_stack_count(c), same = k == calc_stack_count(r) && k == 4 && !strcmp(shown(r), "1.25"); for (int i = 0; i < k; i++) same &= !strcmp(st(c, i), st(r, i)); ok("iPadOS ended the app: the whole stack is there again", calc_rpn(r) && same); type(r, "9"); ok("... and the next number lifts X", calc_stack_count(r) == 5 && !strcmp(st(r, 0), "1.25"));
    calc *b = calc_new(); type(b, "8"); calc_key(b, CK_ADD); calc_paste(b, "4"); calc_key(b, CK_EQ); ok("without RPN: as before", !strcmp(shown(b), "12") && calc_save(b, s, sizeof s) && !strstr(s, "stack")); char many[4000] = "v1\nmode\t0\nrpn\t1\ncur\t1\n"; for (int i = 0; i < 300; i++) strcat(many, "stack\t2\n"); ok("a kept text with far too many is taken as far as it goes", calc_restore(calc_new(), many));
    return bad; }
EOM
cat > "$W/play.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
@interface AVAudioSession : NSObject + (id)sharedInstance; @end @implementation AVAudioSession + (id)sharedInstance { return nil; } @end
static const void *kMARequestedVolumeKey = &kMARequestedVolumeKey; static float gMult = 1; static float MAOwnVolumeMultiplier(void) { return gMult; } static NSHashTable *gList; static void MATrackPlayer(id p) { [gList addObject:p]; } static int gMix; static void MARefreshMixBeforeActivation(id s) { gMix++; }
#include "started.inc"
@interface Player : NSObject @property BOOL playing, throughFade; @property float real; @property double fade; - (void)setVolume:(float)v; - (void)setVolume:(float)v fadeDuration:(double)d; - (BOOL)play; - (BOOL)playAtTime:(double)t; @end
@implementation Player - (instancetype)init { if ((self = [super init])) _real = 1; return self; } - (BOOL)o_play { self.playing = YES; return YES; } - (BOOL)o_at:(double)t { self.playing = YES; return YES; } - (void)o_set:(float)v fade:(double)d { self.real = v; self.fade = d; } - (void)o_set:(float)v { if (self.throughFade) [self setVolume:v fadeDuration:0]; else self.real = v; }
#include "player.inc"
@end
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void slider(float m) { gMult = m; for (Player *p in gList.allObjects) { NSNumber *r = objc_getAssociatedObject(p, kMARequestedVolumeKey); [p setVolume:r ? r.floatValue : 1]; } }
#define near(a, b) (fabs((double)(a) - (double)(b)) < 0.001)
int main(void) { @autoreleasepool { gList = [NSHashTable weakObjectsHashTable]; Player *a = [Player new], *b = [Player new], *f = [Player new], *t = [Player new]; t.throughFade = YES;
    [a play]; ok("a player whose volume the app never sets: known when it plays, at full level", [gList containsObject:a] && near(a.real, 1) && gMix == 1); slider(0.5); ok("... the slider reaches it", near(a.real, 0.5)); [b playAtTime:3]; ok("one that starts at a time, with the slider down: at that level", near(b.real, 0.5) && gMix == 2); slider(0); ok("... Mute reaches both", near(a.real, 0) && near(b.real, 0)); slider(0.5);
    [f setVolume:0.8 fadeDuration:2]; ok("a fade goes to our part of the level, in its time", near(f.real, 0.4) && f.fade == 2 && [gList containsObject:f]); slider(1); ok("... and the slider up again gives the app's own level", near(f.real, 0.8)); gMult = 0.5; [t setVolume:1]; ok("where one way is the other's inside: laid on once", near(t.real, 0.5) && near([objc_getAssociatedObject(t, kMARequestedVolumeKey) floatValue], 1));
    return bad; } }
EOM
cat > "$W/esc.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
enum { kHIDEscape = 41 }; @interface UIKey : NSObject @property long keyCode; @end @implementation UIKey @end @interface UIPress : NSObject @property (strong) UIKey *key; @end @implementation UIPress @end @interface UIPressesEvent : NSObject @property NSTimeInterval timestamp; @end @implementation UIPressesEvent @end
static BOOL GEOn(void) { return YES; } static BOOL inSpringBoard(void) { return YES; }
@interface Mgr : NSObject @property BOOL isShowingIconContextMenu; @property int gone; @end @implementation Mgr - (void)dismissIconContextMenu { self.isShowingIconContextMenu = NO; self.gone++; } @end static Mgr *gMgr; static id iconManagerOf(id x) { return gMgr; }
@interface Resp : NSObject - (void)pressesBegan:(NSSet *)p withEvent:(UIPressesEvent *)e; @end
#include "mark.inc"
@implementation Resp
#include "ge.inc"
@end
@interface _UIContextMenuView : Resp @end @implementation _UIContextMenuView @end @interface SBIconController : Resp @end @implementation SBIconController @end @interface SBWindowScene : Resp @end @implementation SBWindowScene @end
static void esc(NSArray *chain, double t) { UIPressesEvent *e = [UIPressesEvent new]; e.timestamp = t; UIPress *p = [UIPress new]; p.key = [UIKey new]; p.key.keyCode = kHIDEscape; for (Class c in chain) [[c new] pressesBegan:[NSSet setWithObject:p] withEvent:e]; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool { gMgr = [Mgr new]; Class menu = [_UIContextMenuView class], ic = [SBIconController class], sc = [SBWindowScene class];
    gMgr.isShowingIconContextMenu = YES; esc(@[ic, sc], 1); ok("Esc on a Dock icon's menu closes it", gMgr.gone == 1); gMgr.isShowingIconContextMenu = YES; esc(@[menu], 2); ok("a Home Screen icon's menu closes itself", gMgr.gone == 1);
    esc(@[ic, sc], 3); ok("... the next menu, a Dock icon's: one Esc is enough", gMgr.gone == 2); gMgr.isShowingIconContextMenu = YES; esc(@[menu, ic, sc], 4); ok("... a press that went through the menu is the menu's all the way up", gMgr.gone == 2); return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1/e"; local r=0 T=$2; cp "$T"/calculatorapp/engine/*.[ch] "$1/e/"; clang -std=c99 -O1 -fsanitize=address,undefined -Wno-missing-field-initializers -I"$1/e" -o "$1/c" "$1/e/calc.c" "$1/e/cdec.c" "$W/calc.c" -lm || return 9; ASAN_OPTIONS=detect_leaks=0 "$1/c" || r=1
  { grep '^static __thread int gMAPlayerVolumeDepth;' "$T/mixaudio/MixAudio.x"; fn "$T/mixaudio/MixAudio.x" 'static void MATrackStartedPlayer(id player) {'; } > "$1/started.inc"
  awk '/^%hook AVAudioPlayer/{f=1; next} f&&/^- \(float\)volume/{exit} f{print}' "$T/mixaudio/MixAudio.x" | awk '/^#if DEBUG/{s=1} !s{ if (/^- \(BOOL\)play \{/) m="p"; else if (/^- \(BOOL\)playAtTime/) m="a"; else if (/fadeDuration:\(NSTimeInterval\)/) m="f"; else if (/^- \(void\)setVolume/) m="s";
      gsub(/%orig\(volume \* MAOwnVolumeMultiplier\(\), duration\)/, "[self o_set:volume * MAOwnVolumeMultiplier() fade:duration]"); gsub(/%orig\(volume \* mult\)/, "[self o_set:volume * mult]"); gsub(/%orig/, m=="p" ? "[self o_play]" : m=="a" ? "[self o_at:time]" : m=="f" ? "[self o_set:volume fade:duration]" : "[self o_set:volume]"); print } /^#endif/{s=0}' > "$1/player.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$1" -o "$1/p" "$W/play.m" || return 9; "$1/p" || r=1
  grep -E '^static (__thread BOOL gSawContextMenuView|NSTimeInterval gSawContextMenuAt)' "$T/graveescape/GraveEscape.x" > "$1/mark.inc"; awk '/^%group GESpringBoard/{g=1} g&&/^- \(void\)pressesBegan/{f=1} f{print} f&&/^}/{exit}' "$T/graveescape/GraveEscape.x" | sed 's/%orig;/;/' > "$1/ge.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$1" -o "$1/g" "$W/esc.m" || return 9; "$1/g" || r=1; return $r; }
sites() { local T=$1; [ "$(grep -c '(flags & SHIFT_FLAG) && !(flags & (COMMAND_FLAG | GLOBE_FLAG)) && ' "$T/brightnesskey/BrightnessKey.x")" = 2 ] && grep -q '& GLOBE_FLAG) && !(key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift)) && (key.keyCode == OPTION_KEYCODE' "$T/volumeglobe/VolumeGlobe.x" && awk '/if \(prop == kAudioUnitProperty_StreamFormat\)/{a=1} a&&/pthread_mutex_lock\(&gMAUnitsLock\)/{b=1} b&&/MAStateFor\(unit\)/{c=1} END{exit !c}' "$T/mixaudio/MixAudio.x"; }
T0=$(cd "$R" && pwd); go "$W/real" "$T0" || bad=1; if sites "$T0"; then echo "PASS  with Command, Globe or Shift held besides, the backlight and volume chords are another shortcut's start; a unit's format is forgotten under the list's lock"; else echo "FAIL  the backlight and volume chords, or the unit list's lock"; bad=1; fi
[ -n "$TREE" ] && exit $bad; n=0
broke() { n=$((n+1)); local d="$W/b$n" f; for f in calculatorapp/engine/calc.c calculatorapp/engine/calc.h calculatorapp/engine/cdec.c calculatorapp/engine/cdec.h mixaudio/MixAudio.x graveescape/GraveEscape.x; do mkdir -p "$d/tree/${f%/*}"; cp "$R/$f" "$d/tree/$f"; done; A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/tree/$2"; cmp -s "$R/$2" "$d/tree/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; grep -m2 error "$d/log"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "every grouping sign goes out" calculatorapp/engine/calc.c 'point = g == 0;' 'point = 0;'
broke "only groups of three count (683)" calculatorapp/engine/calc.c 'if (g != first) return 1;' 'if (g != first) return 0;'
broke "a number written the other way round is taken as it stands" calculatorapp/engine/calc.c 'if (g < 0) { group = c->dec; dec = c->group; }' ' '
broke "0.123 is a hundred and twenty-three" calculatorapp/engine/calc.c "!(before == 1 && g[-1] == '0')" '1'
broke "the sentence's full stop counts (up to 1.9.5.2)" calculatorapp/engine/calc.c 'strchr(" \t\r\n.,", whole[n - 1])' '0'
broke "a pasted number does not lift" calculatorapp/engine/calc.c $'if (c->lift && c->has_cur) rpn_push(c, rpn_x(c));\n        set_cur' $';\n        set_cur'
broke "the next digit writes over it" calculatorapp/engine/calc.c 'c->lift = 1; c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;' 'c->lift = 0; c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;'
broke "the stack is not kept" calculatorapp/engine/calc.c 'if (c->rpn) for (int i = 0; i < c->nv; i++)' 'if (0) for (int i = 0; i < c->nv; i++)'
broke "a player is known only by its volume" mixaudio/MixAudio.x $'    MATrackStartedPlayer(self);\n    return %orig;\n}\n- (BOOL)playAtTime' $'    return %orig;\n}\n- (BOOL)playAtTime'
broke "the level is laid on twice" mixaudio/MixAudio.x $'    gMAPlayerVolumeDepth++;\n    %orig(volume * mult);' $'    %orig(volume * mult);'
broke "the mark stays for the next press" graveescape/GraveEscape.x 'gSawContextMenuAt != event.timestamp' 'gSawContextMenuAt < 0'
fi
exit $bad
