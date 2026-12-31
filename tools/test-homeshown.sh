#!/bin/bash
# Mac test of Home Minimizes Windows + Adapt to Trackpad & Mouse as Settings shows them (1.8.9.6 H68; plans/designs/H68-home-minimizes-adapted-state.md):
# 1. Pure C rules (DMHomeAwayRowFor + DMHomeAdaptRowFor): 16-case matrix, live sequence, 18-start BFS reachability walk (no switch trap), ASan + UBSan, and held mode.
# 2. Live notifyd writer -> reader sequence + post-cancel quietness (test-homeshownlive.m).
# 3. Footer composition run as built from MSBRootListController.m.
# 4. Wiring in MSBRootListController.m, HomeAway.h, InputDevices.h, MSBDInputRouter.x, and StatusBar.x.
# 5. Made-to-fail copies (catching 68's switch-trap Adapt rule, stored-off greying, uncancelled observer, and every rule/footer/live/wiring fault).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
fails=0
X="$W/m07view.x"; IR=../statusbar/MSBDInputRouter.x; HA=../statusbar/HomeAway.h; PM=../statusbar/macstatusbarprefs/MSBRootListController.m; ID=../common/InputDevices.h
fn() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }

# ---- 1. the rules + BFS reachability walk (-O2, ASan+UBSan, and held mode)
clang -std=c11 -O2 -Wall -Werror -o "$W/ths" test-homeshown.c && "$W/ths" || fails=1
clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -Wall -Werror -o "$W/ths_san" test-homeshown.c && "$W/ths_san" >/dev/null || fails=1
clang -std=c11 -O1 -Wall -Werror -DTEST_HELD_MODE=1 -DMSBD_HOME_SHOWN_SHIPPED=0 -o "$W/ths_held" test-homeshown.c && "$W/ths_held" || fails=1

# ---- 2. the live note on notifyd (test-homeshownlive.m)
clang -fobjc-arc -Wall -Werror -Wno-unused-function -I../common -framework Foundation -o "$W/thl" test-homeshownlive.m && "$W/thl" || fails=1

# ---- 3. the footer line, run as built from MSBRootListController.m
footer() {
  local d; d=$(mktemp -d "$W/ft.XXXX")
  { echo '#import <Foundation/Foundation.h>'
    fn "$1" 'static NSString *MSBGroupedRowSentence(NSString *rowKey) {'
    grep -F '#define kMSBHomeAdaptedLine ' "$1"
    fn "$1" 'static NSString *MSBHomeAdaptedFooter(NSString *footer, int adapted) {'
    cat <<'OBJC'
int main(void) {
    @autoreleasepool {
        int bad = 0;
        NSString *home = MSBGroupedRowSentence(@"homeMinimizesWindows"), *adapt = MSBGroupedRowSentence(@"homeMinimizesAdapt"), *snap = MSBGroupedRowSentence(@"snapWindowsToEdges");
        NSString *resize = MSBGroupedRowSentence(@"flexResizeWindows"), *line = kMSBHomeAdaptedLine;
        NSString *base = [@[snap, home, adapt, resize] componentsJoinedByString:@"\n\n"];
        NSString *with = [@[snap, home, adapt, line, resize] componentsJoinedByString:@"\n\n"];
        struct { const char *what; NSString *in; int adapted; NSString *want; } t[] = {
            {"adapted: the line right after Adapt to Trackpad & Mouse's sentence", base, 1, with},
            {"adapted again: the line once (no second copy)", with, 1, with},
            {"not adapted: the line taken out, the footer as composed", with, 0, base},
            {"not adapted, no line: unchanged", base, 0, base},
            {"Adapt's row left out: the line after Home Minimizes Windows' sentence", [@[snap, home, resize] componentsJoinedByString:@"\n\n"], 1, [@[snap, home, line, resize] componentsJoinedByString:@"\n\n"]},
            {"neither sentence: the line last", [@[snap, resize] componentsJoinedByString:@"\n\n"], 1, [@[snap, resize, line] componentsJoinedByString:@"\n\n"]},
            {"no footer: the line alone", nil, 1, line},
            {"no footer, not adapted: empty (the footer removed)", nil, 0, @""},
        };
        for (unsigned i = 0; i < sizeof t / sizeof t[0]; i++) {
            NSString *got = MSBHomeAdaptedFooter(t[i].in, t[i].adapted);
            BOOL ok = [got isEqualToString:t[i].want];
            printf("%s  footer: %s\n", ok ? "PASS" : "FAIL", t[i].what);
            if (!ok) { bad = 1; printf("      got: %s\n", got.UTF8String); }
        }
        BOOL words = [line hasPrefix:@"Home Minimizes Windows is off "] && [line containsString:@"Adapt to Trackpad & Mouse is on"] && [line hasSuffix:@"."]
            && [line rangeOfString:@"\u2014"].location == NSNotFound && [line rangeOfString:@"\u2013"].location == NSNotFound && [line rangeOfString:@" -- "].location == NSNotFound
            && [line.lowercaseString rangeOfString:@"we "].location == NSNotFound && [[line componentsSeparatedByString:@". "] count] == 1;
        printf("%s  footer: the line's words (one sentence, no dash, never \"we\", the rows' names)\n", words ? "PASS" : "FAIL");
        return bad || !words;
    }
}
OBJC
  } > "$d/f.m"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -include ../common/Texts.h -framework Foundation -o "$d/f" "$d/f.m" 2>"$d/cc" || { cat "$d/cc" | head -5; return 1; }
  "$d/f"
}
footer "$PM" || fails=1

# ---- 4. the wiring (over X IR HA PM ID, so made-to-fail copies run the exact same checks)
wire() {
  local q=$1 n=0
  c() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  c "hold switch MSBD_HOME_SHOWN_SHIPPED defined to 1 in HomeAway.h, guarding the feature marker and page hooks" \
    "grep -qxF '#define MSBD_HOME_SHOWN_SHIPPED 1' \$HA && grep -qF 'DM_FEATURE_MARK(\"home-minimizes-shown\");' \$PM"
  c "the switch shows what Home does now: -readPreferenceValue: answers Home Minimizes Windows from the rule before reading the stored value" \
    "fn \$PM '- (id)readPreferenceValue:(PSSpecifier *)specifier {' > \"\$W/rp\" && grep -qF 'if ([[specifier propertyForKey:@\"key\"] isEqual:@\"homeMinimizesWindows\"]) return @((BOOL)MSBHomeRowNow().shown);' \"\$W/rp\" \
     && awk '/isEqual:@\"homeMinimizesWindows\"\\]\\) return @\\(\\(BOOL\\)MSBHomeRowNow\\(\\).shown\\);/{a=NR} /id value = \\[super readPreferenceValue:specifier\\];/{b=NR} END{exit !(a && b > a)}' \"\$W/rp\""
  c "  ... both row helpers pass the rule's inputs as SpringBoard reads them: never set = on, MSBDPointerAttached, MSBDGateWanted" \
    "fn \$PM 'static DMHomeAwayRow MSBHomeRowNow(void) {' | grep -qxF '	return DMHomeAwayRowFor(MSBHomePrefOn(CFSTR(\"homeMinimizesWindows\")), MSBHomePrefOn(CFSTR(\"homeMinimizesAdapt\")), MSBDPointerAttached(), MSBDGateWanted());' \
     && fn \$PM 'static DMHomeAdaptRow MSBHomeAdaptRowNow(void) {' | grep -qxF '	return DMHomeAdaptRowFor(MSBHomePrefOn(CFSTR(\"homeMinimizesWindows\")), MSBHomePrefOn(CFSTR(\"homeMinimizesAdapt\")), MSBDPointerAttached(), MSBDGateWanted());' \
     && fn \$PM 'static DMHomeAwayRow MSBHomeRowNow(void) {' | grep -qxF '	CFPreferencesAppSynchronize(kMSBBarDomain);' \
     && fn \$PM 'static int MSBHomePrefOn(CFStringRef key) {' | grep -qxF '	int on = !(v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue(v));   // (never set: on)' \
     && grep -qF '#include \"../HomeAway.h\"' \$PM && grep -qF '#import \"../../common/InputDevices.h\"' \$PM"
  c "  ... SpringBoard's rule itself: DMHomeAwayRowFor derives adapted from DMHomeAwayOn, and DMHomeAdaptRowFor keeps Adapt tappable while running" \
    "awk '/^static inline DMHomeAwayRow DMHomeAwayRowFor\\(/,/^}/' \$HA | grep -qF 'r.adapted = (running && stored && !DMHomeAwayOn(stored, adapt, pointer)) ? 1 : 0;' \
     && awk '/^static inline DMHomeAdaptRow DMHomeAdaptRowFor\\(/,/^}/' \$HA | grep -qF 'r.enabled = running ? 1 : 0;' \
     && grep -qxF 'static inline int DMHomeAwayOn(int on, int adapt, int pointer) { return on && !(adapt && pointer); }' \$HA"
  c "  ... the pointer word the page reads is the one SpringBoard's bridge writes in MSBDInputRouter.x (set state, then post note)" \
    "grep -qxF '#define MSBD_POINTER_STATE \"com.besiktasliseba.macpointer.device\"            // (1 = a trackpad or mouse attached; SpringBoard'\"'\"'s MacPointer bridge)' \$ID \
     && grep -qF '#define MSBD_POINTER_CHANGED \"com.besiktasliseba.macpointer.device.changed\"' \$ID \
     && fn \$IR 'static void DMPointerDeviceApply(uint64_t attached) {' > \"\$W/pa\" && awk '/notify_register_check\\(\"com.besiktasliseba.macpointer.device\", &tDevice\\);/{a=NR} /notify_set_state\\(tDevice, attached\\);/{b=NR} /notify_post\\(\"com.besiktasliseba.macpointer.device.changed\"\\);/{c=NR} END{exit !(a && b > a && c > b)}' \"\$W/pa\" \
     && fn \$IR 'static void DMPointerDeviceCheck(void) {' | grep -qF 'SEL sel = NSSelectorFromString(@\"isHardwarePointingDeviceAttached\");' \
     && fn \$X '__attribute__((noinline)) static int DMHomeAdaptPointer(void) {' | grep -qF 'SEL s = NSSelectorFromString(@\"isHardwarePointingDeviceAttached\");'"
  c "the rows: HM greyed while adapted, shown state recorded, reloaded only on change; Window Behavior footer updated; Adapt updated via DMHomeAdaptRowFor" \
    "fn \$PM '- (void)msb_updateHomeShownRow:(BOOL)reload {' > \"\$W/sr\" && grep -qxF '	DMHomeAwayRow r = MSBHomeRowNow();' \"\$W/sr\" \
     && grep -qxF '		[spec setProperty:@((BOOL)r.enabled) forKey:@\"enabled\"];' \"\$W/sr\" && grep -qxF '		[spec setProperty:@((BOOL)r.shown) forKey:@\"msbHomeShown\"];' \"\$W/sr\" \
     && grep -qxF '		if (reload && (!shown || shown.boolValue != (BOOL)r.shown || !enabled || enabled.boolValue != (BOOL)r.enabled)) [self reloadSpecifier:spec animated:YES];' \"\$W/sr\" \
     && grep -qxF '		if (![spec.identifier isEqualToString:@\"HOME_MINIMIZES_WINDOWS\"]) continue;' \"\$W/sr\" \
     && grep -qxF '		if ([spec.identifier isEqualToString:kMSBDWindowBehaviorGroupID]) {' \"\$W/sr\" && grep -qF 'now = MSBHomeAdaptedFooter(was, r.adapted);' \"\$W/sr\" \
     && grep -qxF '			if (reload) [self reloadSpecifier:spec animated:NO];' \"\$W/sr\""
  c "  ... built with the page and updated through -msb_updateHomeRows: on either switch's change" \
    "fn \$PM '- (void)msb_updateHomeAdaptRow:(BOOL)reload {' | grep -qF '[self msb_updateHomeShownRow:reload];' \
     && fn \$PM '- (void)msb_updateHomeRows:(BOOL)reload {' | grep -qF '[self msb_updateHomeAdaptRow:reload];' \
     && fn \$PM '- (NSArray *)specifiers {' | grep -qF '[self msb_updateHomeAdaptRow:NO];' \
     && fn \$PM '- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {' > \"\$W/sp\" \
     && awk '/\\[self msbd_noteSwitch:value specifier:specifier\\];/{a=NR} /isEqual:@\"homeMinimizesWindows\"\\]\\) \\[specifier setProperty:@\\(\\[value boolValue\\]\\) forKey:@\"msbHomeShown\"\\];/{b=NR} /\\[super setPreferenceValue:value specifier:specifier\\];/{if(!c)c=NR} END{exit !(a && b > a && c > b)}' \"\$W/sp\" \
     && grep -qF 'if ([[specifier propertyForKey:@\"key\"] isEqual:@\"homeMinimizesWindows\"]) { [self msb_updateHomeRows:YES]; return; }' \"\$W/sp\" \
     && grep -qF 'if ([[specifier propertyForKey:@\"key\"] isEqual:@\"homeMinimizesAdapt\"]) { [self msb_updateHomeRows:YES]; return; }' \"\$W/sp\""
  c "live observer lifecycle: registered in -viewWillAppear: while visible, cancelled and zeroed in -viewDidDisappear: and -dealloc" \
    "awk '/^@implementation MSBWindowsListController/,/^@end/' \$PM > \"\$W/wl\" \
     && grep -qF 'notify_register_dispatch(MSBD_POINTER_CHANGED, &_msbPointerToken, dispatch_get_main_queue(), ^(int t) { [weakSelf msb_updateHomeRows:YES]; })' \"\$W/wl\" \
     && awk '/^- \\(void\\)msb_stopPointerWatch \\{/,/^}/' \"\$W/wl\" | grep -qF 'notify_cancel(_msbPointerToken);' \
     && awk '/^- \\(void\\)msb_stopPointerWatch \\{/,/^}/' \"\$W/wl\" | grep -qF '_msbPointerToken = 0;' \
     && awk '/^- \\(void\\)viewDidDisappear:\\(BOOL\\)animated \\{/,/^}/' \"\$W/wl\" | grep -qF '[self msb_stopPointerWatch];' \
     && awk '/^- \\(void\\)dealloc \\{/,/^}/' \"\$W/wl\" | grep -qF '[self msb_stopPointerWatch];' \
     && grep -qF '[self msb_updateHomeRows:YES];' \"\$W/wl\" \
     && [ \"\$(grep -c 'notify_register_dispatch(MSBD_POINTER_CHANGED' \$PM)\" = 1 ]"
  c "the stored value is never written for display: no CFPreferences write of either key in Settings, SpringBoard or the helpers" \
    "! grep -rnE 'CFPreferencesSet[A-Za-z]*Value\\(CFSTR\\(\"homeMinimizes(Windows|Adapt)\"\\)' ../statusbar ../macsettings ../common ../dock \
     && fn \$PM '- (void)msb_updateHomeShownRow:(BOOL)reload {' > \"\$W/nw\" && fn \$PM 'static DMHomeAwayRow MSBHomeRowNow(void) {' >> \"\$W/nw\" && fn \$PM 'static DMHomeAdaptRow MSBHomeAdaptRowNow(void) {' >> \"\$W/nw\" && fn \$PM 'static int MSBHomePrefOn(CFStringRef key) {' >> \"\$W/nw\" \
     && ! grep -qE 'CFPreferencesSet|setPreferenceValue|notify_post|synchronize\\]|writeToFile' \"\$W/nw\" \
     && ! grep -n 'homeMinimizesWindows' \$PM | grep -qE 'CFPreferencesSet|setValue:|setObject:'"
  return $n
}
wire || fails=1

echo "== made-to-fail copies (each must fail)"
mk=0
mutw() {
  local d="$W/mw$((++mk))" v=$2 o; o=${!v}; mkdir -p "$d"; perl -0777 -pe "$3" "$o" > "$d/f"
  if cmp -s "$d/f" "$o"; then echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; fi
  if (eval "$v=\"$d/f\""; wire q); then echo "FAIL  made to fail ($1): still passes"; fails=1; else echo "PASS  made to fail ($1): caught"; fi
}
mutw "the switch showing the stored value (no adapted state)" PM 's/return \@\(\(BOOL\)MSBHomeRowNow\(\)\.shown\);/return \@((BOOL)MSBHomePrefOn(CFSTR("homeMinimizesWindows")));/'
mutw "the rule without the pointer" PM 's/MSBHomePrefOn\(CFSTR\("homeMinimizesAdapt"\)\), MSBDPointerAttached\(\), MSBDGateWanted\(\)\);/MSBHomePrefOn(CFSTR("homeMinimizesAdapt")), 0, MSBDGateWanted());/'
mutw "Adapt read off when never set" PM 's/(static int MSBHomePrefOn\(CFStringRef key\) \{\n[^\n]*\n)\tint on = !\(v && CFGetTypeID\(v\) == CFBooleanGetTypeID\(\) && !CFBooleanGetValue\(v\)\);/$1\tint on = v \&\& CFGetTypeID(v) == CFBooleanGetTypeID() \&\& CFBooleanGetValue(v);/'
mutw "the stored value written when adapted" PM 's/(\tDMHomeAwayRow r = MSBHomeRowNow\(\);\n)/$1\tif (r.adapted) { CFPreferencesSetAppValue(CFSTR("homeMinimizesWindows"), kCFBooleanFalse, kMSBBarDomain); CFPreferencesAppSynchronize(kMSBBarDomain); }\n/'
mutw "the stored value written through the page's setter" PM 's/(\tDMHomeAwayRow r = MSBHomeRowNow\(\);\n)/$1\tif (r.adapted) [self setPreferenceValue:\@NO specifier:[self specifierForID:\@"HOME_MINIMIZES_WINDOWS"]];\n/'
mutw "the row not greyed while adapted" PM 's/\[spec setProperty:\@\(\(BOOL\)r\.enabled\) forKey:\@"enabled"\];/[spec setProperty:\@YES forKey:\@"enabled"];/'
mutw "no live update on a pointer change" PM 's/\^\(int t\) \{ \[weakSelf msb_updateHomeRows:YES\]; \}\)/^(int t) { })/'
mutw "the pointer note left watched when leaving the page (-viewDidDisappear: missing stop)" PM 's/(- \(void\)viewDidDisappear:\(BOOL\)animated \{\n\t\[super viewDidDisappear:animated\];\n)\t\[self msb_stopPointerWatch\];\n/$1/'
mutw "the pointer token not zeroed on cancel (double-cancel / no re-register on return)" PM 's/\t\t_msbPointerToken = 0;\n//'
mutw "the pointer note left watched on dealloc" PM 's/(- \(void\)dealloc \{\n)\t\[self msb_stopPointerWatch\];\n/$1/'
mutw "Adapt's change not shown live" PM 's/isEqual:\@"homeMinimizesAdapt"\]\) \{ \[self msb_updateHomeRows:YES\]; return; \}/isEqual:\@"homeMinimizesAdapt"]) { return; }/'
mutw "the page not following when built (Adapt's update without shown row)" PM 's/\t\[self msb_updateHomeShownRow:reload\];[^\n]*\n//'
mutw "the footer line never given" PM 's/now = MSBHomeAdaptedFooter\(was, r\.adapted\);/now = was ?: \@"";/'
mutw "the feature marker missing" PM 's/\tDM_FEATURE_MARK\("home-minimizes-shown"\);\n//'
mutw "the rule's shown state not SpringBoard's" HA 's/r\.adapted = \(running && stored && !DMHomeAwayOn\(stored, adapt, pointer\)\) \? 1 : 0;/r.adapted = (running \&\& stored \&\& adapt) ? 1 : 0;/'
mutw "the page reading another word than SpringBoard writes" ID 's/#define MSBD_POINTER_CHANGED "com\.besiktasliseba\.macpointer\.device\.changed"/#define MSBD_POINTER_CHANGED "com.besiktasliseba.macpointer.changed"/'
mutw "SpringBoard posting before it sets the word" IR 's/(\s*)notify_set_state\(tDevice, attached\);\n(\s*)notify_post\("com\.besiktasliseba\.macpointer\.device\.changed"\);/$1notify_post("com.besiktasliseba.macpointer.device.changed");\n$2notify_set_state(tDevice, attached);/'

mutft() {
  local d="$W/mf$((++mk))"; mkdir -p "$d"; perl -0777 -pe "$2" "$PM" > "$d/f"
  if cmp -s "$d/f" "$PM"; then echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; fi
  if footer "$d/f" > "$d/out" 2>&1; then echo "FAIL  made to fail ($1): still passes"; fails=1; else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$d/out") case(s) fail)"; fi
}
mutft "the line always last" 's/\[paras insertObject:kMSBHomeAdaptedLine atIndex:at == NSNotFound \? paras\.count : at \+ 1\];/[paras addObject:kMSBHomeAdaptedLine];/'
mutft "the line never taken out" 's/\t\[paras removeObject:kMSBHomeAdaptedLine\];\n//'
mutft "the line with a dash" 's/(#define kMSBHomeAdaptedLine TX\(\@"Home Minimizes Windows is off while a trackpad or mouse is connected), because/$1 -- because/'

mutl() {
  local d="$W/ml$((++mk))"; mkdir -p "$d/common" "$d/statusbar" "$d/tools"; cp ../common/InputDevices.h "$d/common/"; cp "$HA" "$d/statusbar/"; cp test-homeshownlive.m "$d/tools/"
  perl -0777 -pi -e "$3" "$d/$2"
  if cmp -s "$d/$2" "../$2"; then echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; fi
  if clang -fobjc-arc -Wall -Werror -Wno-unused-function -I"$d/common" -framework Foundation -o "$d/t" "$d/tools/test-homeshownlive.m" 2>/dev/null && ! "$d/t" > "$d/out"; then echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$d/out") step(s) fail)"
  else echo "FAIL  made to fail ($1): test-homeshownlive.m still passes"; fails=1; fi
}
mutl "the page watching another note than SpringBoard posts" common/InputDevices.h 's/#define MSBD_POINTER_CHANGED "com\.besiktasliseba\.macpointer\.device\.changed"/#define MSBD_POINTER_CHANGED "com.besiktasliseba.macpointer.changed"/'
mutl "the page reading another word than SpringBoard sets" common/InputDevices.h 's/#define MSBD_POINTER_STATE "com\.besiktasliseba\.macpointer\.device"/#define MSBD_POINTER_STATE "com.besiktasliseba.macpointer.config"/'
mutl "the live row ignoring the pointer" statusbar/HomeAway.h 's/r\.adapted = \(running && stored && !DMHomeAwayOn\(stored, adapt, pointer\)\) \? 1 : 0;/r.adapted = 0;/'

mutc() {
  local d="$W/mc$((++mk))"; mkdir -p "$d"; perl -0777 -pe "$2" "$HA" > "$d/HomeAway.h"
  if cmp -s "$d/HomeAway.h" "$HA"; then echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; fi
  if clang -std=c11 -O1 -Wall -Werror -DHOMEAWAY_PATH="\"$d/HomeAway.h\"" -o "$d/t" test-homeshown.c 2>/dev/null && ! "$d/t" > "$d/out"; then echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$d/out") case(s) fail)"
  else echo "FAIL  made to fail ($1): test-homeshown.c still passes"; fails=1; fi
}
mutc "68's switch-trap Adapt rule (Adapt greyed while HM is off -> BFS reachability fails)" 's/(static inline DMHomeAdaptRow DMHomeAdaptRowFor[^{]*\{[^#]*#if MSBD_HOME_SHOWN_SHIPPED\n\s*\(void\)storedHM;\n\s*)r\.enabled = running \? 1 : 0;/${1}r.enabled = (running \&\& storedHM) ? 1 : 0;/'
mutc "Home Minimizes Windows greyed when stored off (BFS reachability fails)" 's/r\.enabled = \(running && !r\.adapted\) \? 1 : 0;/r.enabled = (running \&\& stored \&\& !r.adapted) ? 1 : 0;/'
mutc "Adapt enabled even when our code is not running" 's/(static inline DMHomeAdaptRow DMHomeAdaptRowFor[^{]*\{[^#]*#if MSBD_HOME_SHOWN_SHIPPED\n\s*\(void\)storedHM;\n\s*)r\.enabled = running \? 1 : 0;/${1}r.enabled = 1;/'
mutc "shown as stored (Adapt ignored)" 's/r\.shown = \(stored && !r\.adapted\) \? 1 : 0;/r.shown = stored ? 1 : 0;/'
mutc "the stored off greyed by the pointer" 's/r\.enabled = \(running && !r\.adapted\) \? 1 : 0;/r.enabled = (running \&\& !(adapt \&\& pointer)) ? 1 : 0;/'
mutc "adapted for a stored off" 's/r\.adapted = \(running && stored && !DMHomeAwayOn\(stored, adapt, pointer\)\) \? 1 : 0;/r.adapted = (running \&\& adapt \&\& pointer) ? 1 : 0;/'
mutc "the pointer read inverted" 's/r\.adapted = \(running && stored && !DMHomeAwayOn\(stored, adapt, pointer\)\) \? 1 : 0;/r.adapted = (running \&\& stored \&\& !DMHomeAwayOn(stored, adapt, !pointer)) ? 1 : 0;/'
mutc "adapted without our code running" 's/r\.adapted = \(running && stored && !DMHomeAwayOn\(stored, adapt, pointer\)\) \? 1 : 0;/r.adapted = (stored \&\& !DMHomeAwayOn(stored, adapt, pointer)) ? 1 : 0;/'

[ $fails = 0 ] && echo "test-homeshown: all pass" || echo "test-homeshown: FAILED"
exit $fails
