#!/bin/bash
# FEATURE: windows
# Mac test of SMLaunchAlone.h (statusbar): an app opened from its icon at the Home Screen that SpringBoard builds as its whole last stage (roles
# already set; an icon tap within ~0.1 s of a Home press on iPadOS 16.6) opens alone when nothing is on screen to keep, as a launch from the Home
# Screen does; App Switcher cards, Command-Tab and switcher gestures (other event labels) keep the stage they ask for. Then the sites
# (DMSMJoinStageAsked's no-desktop branch, the Home Screen tap record in DMSMAddToStage) and made-to-fail copies.
# Second rule (DMMSWFromHomeAway): with Mac Switcher desktops a launch from the Home Screen leaves the current desktop's windows that are not on
# screen away, minimized, and opens the app alone (they came back with it after a SpringBoard start whose desktop was not brought back); its site
# in the Mac Switcher's launch join (DMMSWSMJoin).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
CF="-fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
clang -O2 $CF -o "$W/tla" test-smlaunchalone.m && "$W/tla" || fails=1
fn() { awk -v h="$2" '!p && index($0, h) && /\{[ \t]*(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }
sites() {   # sites <statusbar dir> [quiet]
  local D="$1" Q="$2" f=0
  c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; f=1; fi; }
  c "DMSMJoinStageAsked opens an icon launch alone when there is no desktop to keep (Mac Switcher desktops included), before leaving the transition as built" \
    "fn $D/MSBDStageDesktops.x 'void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked) {' | awk '/^    if \(!decision\) \{/{d=NR} /DMSMJoinLaunchAlone\(ctx, asked, askedW, askedEntity, label, identity, askedText, &alone\)\) \{/{a=NR} /roles already set \(%@\): left as SpringBoard built it -- %@\", askedText, why/{l=NR} END{exit !(d && a > d && l > a)}'"
  c "the guard covers Mac Switcher desktops (no desktop windows either way) and records only the alone window on the empty current desktop" \
    "fn $D/MSBDStageDesktops.x 'void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked) {' | grep -qF 'if (!tv && !deskW.count && [why isEqualToString:@\"no desktop to keep\"]' \
     && fn $D/MSBDStageDesktops.x 'void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked) {' | grep -qF 'if (mswWins && alone) DMMSWSMAskedOnEmpty(@[alone]);'"
  c "DMSMJoinLaunchAlone reads the rule with the Home Screen tap's app, writes the app alone in role 1 and empties every other role" \
    "fn $D/MSBDStageDesktops.x 'static BOOL DMSMJoinLaunchAlone(' | grep -qF 'DMSMLaunchAloneIndex([label isKindOfClass:[NSString class]] ? label : nil, YES, bs, rs, DMSMHomeTapLaunching());' \
     && fn $D/MSBDStageDesktops.x 'static BOOL DMSMJoinLaunchAlone(' | grep -qF 'NSArray<NSArray *> *plan = DMSMPlanFitted(identity, @[@[e, @1, a]]);' \
     && fn $D/MSBDStageDesktops.x 'static BOOL DMSMJoinLaunchAlone(' | grep -qF 'DMSMCtxClearOtherRoles(ctx, plan);' \
     && grep -qF '#include \"SMLaunchAlone.h\"' $D/MSBDStageDesktops.x"
  c "DMSMAddToStage records the app a Home Screen tap hands to SpringBoard's launch (both Home Screen branches)" \
    "[ \"\$(fn $D/MSBDStagePlacement.x 'BOOL DMSMAddToStage(NSString *bundle, UIView *from) {' | grep -c 'DMSMNoteHomeTap(bundle); return DMSMAddNo(bundle, @\"from the Home Screen')\" = 2 ] \
     && grep -qF 'MSBD_STAGE_MODULE_SHARED NSString *DMSMHomeTapLaunching(void);' $D/MSBDStageManagerInternal.h"
  c "DMMSWSMJoin leaves the current desktop's windows away for a launch from the Home Screen (the iPad's desktops, not the app's other desktop), before the others are planned" \
    "fn $D/MSBDMacSwitcher.m 'static BOOL DMMSWSMJoin(id ctx, id act, NSString *key) {' | awk '/DMMSWFromHomeAway\(DMMSWSMLaunchFromHome\(ctx\), target == cur && DMMSWIsMain\(\), wins.count, mi\);/{a=NR} /^    NSMutableArray \*others = /{o=NR} /^    if \(!mine && wins.count >= DMSMWindowCap\(\)/{n=NR} END{exit !(a && o && n && a < n && n < o)}' \
     && grep -qF '#include \"SMLaunchAlone.h\"' $D/MSBDMacSwitcher.m"
  c "the windows left away are marked minimized and only the window that opens stays among the desktop's" \
    "fn $D/MSBDMacSwitcher.m 'static BOOL DMMSWSMJoin(id ctx, id act, NSString *key) {' | grep -qF 'if ([away containsIndex:i]) { DMSMSetMinimized(wins[i][3], YES); [names addObject:DMSMKeyText(wins[i][3])]; }' \
     && fn $D/MSBDMacSwitcher.m 'static BOOL DMMSWSMJoin(id ctx, id act, NSString *key) {' | grep -qF 'wins = mi >= 0 ? @[wins[(NSUInteger)mi]] : @[];'"
  c "DMMSWSMLaunchFromHome reads the Home Screen from the layout state the transition starts from (environment 1), as DMSMJoinDesktop does" \
    "fn $D/MSBDMacSwitcher.m 'static BOOL DMMSWSMLaunchFromHome(id ctx) {' | grep -qF 'return DMSMHomeStateOf(((id (*)(id, SEL))objc_msgSend)(ctx, pls), &env, &shown) && env == 1;' \
     && fn $D/MSBDStagePlacement.x 'void DMSMJoinDesktop(id ctx) {' | grep -qF 'BOOL fromHome = !tv && DMSMHomeStateOf(DMSMHomePrevState(ctx), &prevEnv, &prevStage) && prevEnv == 1;'"
  return $f
}
sites ../statusbar || fails=1
[ $fails = 0 ] && echo "site checks pass"
mk() { rm -rf "$W/sb"; mkdir -p "$W/sb"; cp ../statusbar/SMLaunchAlone.h ../statusbar/MSBDStageManagerInternal.h ../statusbar/MSBDStageDesktops.x ../statusbar/MSBDStagePlacement.x ../statusbar/MSBDMacSwitcher.m "$W/sb/"; }
mtf() {
  mk; perl -0777 -pi -e "$3" "$W/sb/$2"
  if cmp -s "$W/sb/$2" "../statusbar/$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if sites "$W/sb" quiet; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "the no-desktop branch leaves an icon launch as SpringBoard built it" MSBDStageDesktops.x 's/DMSMJoinLaunchAlone\(ctx, asked, askedW, askedEntity, label, identity, askedText, &alone\)\) \{/NO) {/'
mtf "with Mac Switcher desktops the launch is left as built (the old guard back)" MSBDStageDesktops.x 's/if \(!tv && !deskW.count && \[why isEqualToString/if (!tv \&\& !mswWins \&\& [why isEqualToString/'
mtf "the alone plan keeps the stage's other roles unset" MSBDStageDesktops.x 's/    DMSMCtxClearOtherRoles\(ctx, plan\);/    (void)plan;/'
mtf "the Home Screen tap is not recorded" MSBDStagePlacement.x 's/DMSMNoteHomeTap\(bundle\); return DMSMAddNo\(bundle, \@"from the Home Screen \(no app in front\)"\)/return DMSMAddNo(bundle, \@"from the Home Screen (no app in front)")/'
mtf "the Mac Switcher's join takes the desktop's windows from the Home Screen as before" MSBDMacSwitcher.m 's/DMMSWFromHomeAway\(DMMSWSMLaunchFromHome\(ctx\), target == cur && DMMSWIsMain\(\), wins.count, mi\);/DMMSWFromHomeAway(NO, target == cur \&\& DMMSWIsMain(), wins.count, mi);/'
mtf "the app's own other desktop loses its windows too" MSBDMacSwitcher.m 's/DMMSWFromHomeAway\(DMMSWSMLaunchFromHome\(ctx\), target == cur && DMMSWIsMain\(\), wins.count, mi\);/DMMSWFromHomeAway(DMMSWSMLaunchFromHome(ctx), YES, wins.count, mi);/'
mtf "the windows left away are not marked minimized" MSBDMacSwitcher.m 's/if \(\[away containsIndex:i\]\) \{ DMSMSetMinimized\(wins\[i\]\[3\], YES\); /if ([away containsIndex:i]) { /'
mtf "the windows left away still join (the list is not cut)" MSBDMacSwitcher.m 's/            wins = mi >= 0 \? \@\[wins\[\(NSUInteger\)mi\]\] : \@\[\];\n//'
mtf "any layout state counts as the Home Screen" MSBDMacSwitcher.m 's/\(ctx, pls\), &env, &shown\) && env == 1;/(ctx, pls), \&env, \&shown);/'
mtr() {   # the rule's own test catches a broken rule
  rm -rf "$W/h"; mkdir -p "$W/h/statusbar" "$W/h/tools"; cp ../statusbar/SMLaunchAlone.h "$W/h/statusbar/"; cp test-smlaunchalone.m "$W/h/tools/"
  perl -0777 -pi -e "$2" "$W/h/statusbar/SMLaunchAlone.h"
  if cmp -s "$W/h/statusbar/SMLaunchAlone.h" ../statusbar/SMLaunchAlone.h; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1
  elif clang -O2 $CF -o "$W/ht" "$W/h/tools/test-smlaunchalone.m" 2>/dev/null && "$W/ht" > /dev/null; then echo "FAIL  made-to-fail ($1): not caught"; fails=1
  else echo "PASS  made-to-fail ($1): caught"; fi
}
mtr "any label opens alone (App Switcher cards too)" 's/ \|\| !\[label isEqualToString:\@"SBUIApplicationIconLaunchEventLabel"\]//'
mtr "a desktop on screen no longer keeps the stage" 's/if \(!noDesktop \|\| /if (/'
mtr "a stage of the launched app's windows only is rewritten too" 's/return other \? best : -1;/return best;/'
mtr "a desktop on screen leaves its windows away too" 's/if \(!fromHome \|\| !onCurrent\) return away;/if (!onCurrent) return away;/'
mtr "the app's other desktop is cut too" 's/if \(!fromHome \|\| !onCurrent\) return away;/if (!fromHome) return away;/'
mtr "the window that opens stays away itself" 's/if \(\(NSInteger\)i != mine\) \[away addIndex:i\];/[away addIndex:i];/'
[ $fails = 0 ] && echo "test-smlaunchalone: all pass" || { echo "test-smlaunchalone: FAILED"; exit 1; }
