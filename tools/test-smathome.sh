#!/bin/bash
# FEATURE: windows
# Mac test of the Stage Manager engine at the iPad's Home Screen (291c, P24, iPadOS 18.5): after a respring the desktop that came back went away
# again while SpringBoard still named the stage's first app (Settings) as its front app. "A front app" was read as "a stage on screen": the menu
# bar named that stage's newest window (a web app) over the empty desktop, and a Dock tap on that app was taken for "in the stage on screen:
# forward" -- nothing came. Now the iPad's own layout state decides (DMSMIPadAtHome: environment 1): at its Home Screen no stage of the iPad is on
# screen and no app is in front there. Site checks on the sources, then made-to-fail copies (each site put back as before) that must fail them.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fn() { awk -v h="$2" '!p && index($0, h) == 1 {p=1} p {print} p && /^}/ {exit}' "$1"; }
sites() {   # sites <statusbar dir> [quiet]: 0 when every site is as it must be
  local D="$1" Q="$2" f=0
  c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; f=1; fi; }
  c "the helper: the iPad's own layout state, environment 1 (the Home Screen); NO where it cannot be read" \
    "fn $D/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED BOOL DMSMIPadAtHome(void) {' | grep -qF 'return DMSMHomeStateOf(DMSMHomeCurrentState(), &env, &st) && env == 1;' \
     && grep -qF 'MSBD_STAGE_MODULE_SHARED BOOL DMSMIPadAtHome(void);' $D/MSBDStageManagerInternal.h"
  c "the menu bar's front window: none at the iPad's Home Screen (not the most recent stage because SpringBoard names a front app)" \
    "fn $D/MSBDStageManager.x 'static id DMSMInUseStageNow(void) {' | grep -qF 'else if (DMSMIPadAtHome()) return nil;'"
  c "  ... and no app from SpringBoard's front app there (the app every other part names: DMActiveAppForParts, the trampoline's)" \
    "fn $D/MSBDLegacyEngines.x 'static SBApplication *DMActiveAppForParts(void) {' | grep -qF 'if (!DMSMFrontWindowBundle().length && DMSMIPadAtHome()) return nil;' \
     && grep -qF 'MSBD_INTERNAL SBApplication *MSBDLeg_DMActiveApp(void) { return DMActiveAppForParts(); }' $D/MSBDLegacyEngines.x"
  c "a Dock or Home Screen tap at the iPad's Home Screen: no stage on screen, no app in front -- the usual launch, which brings the app's desktop" \
    "fn $D/MSBDStagePlacement.x 'MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(NSString *bundle, UIView *from) {' | grep -qF 'BOOL home = main && DMSMIPadAtHome();' \
     && fn $D/MSBDStagePlacement.x 'MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(NSString *bundle, UIView *from) {' | grep -qF 'SBApplication *front = home ? nil : DMFrontApp();' \
     && fn $D/MSBDStagePlacement.x 'MSBD_STAGE_MODULE_SHARED BOOL DMSMAddToStage(NSString *bundle, UIView *from) {' | grep -qF 'id al = home ? nil : DMSMFrontStageOnDisplay(identity);'"
  c "an open request at the Home Screen asks no Fit question about a stage that is not on screen" \
    "grep -qF '!DMSMIPadAtHome() && DMFrontApp()) {   // (the Home Screen in front: it opens alone' $D/MSBDStagePlacement.x"
  c "the stage-on-display helper itself unchanged (DMSMFrontStage's fallback and the TV's checks keep their stages)" \
    "fn $D/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED id DMSMFrontStageOnDisplay(id identity) {' | grep -qF 'if (DMSMIsMainIdentity(identity)) { id shown = DMSMShownMainStage(); if (shown) return shown; }' \
     && ! fn $D/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED id DMSMFrontStageOnDisplay(id identity) {' | grep -q 'DMSMIPadAtHome'"
  return $f
}
sites ../statusbar || { echo "test-smathome: FAILED"; exit 1; }
fails=0
mtf() {   # $1 name, $2 file, $3 perl substitution: a copy of the sources with that site as before 291c must FAIL the checks
  rm -rf "$W/sb"; mkdir -p "$W/sb"
  cp ../statusbar/MSBDStageModel.x ../statusbar/MSBDStageManagerInternal.h ../statusbar/MSBDStageManager.x ../statusbar/MSBDLegacyEngines.x ../statusbar/MSBDStagePlacement.x "$W/sb/"
  perl -0pi -e "$3" "$W/sb/$2"
  if cmp -s "$W/sb/$2" "../statusbar/$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if sites "$W/sb" quiet; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "the helper reads any environment" MSBDStageModel.x 's/&& env == 1;/;/'
mtf "the bar's front window: the most recent stage at Home" MSBDStageManager.x 's/\n        else if \(DMSMIPadAtHome\(\)\) return nil;[^\n]*//'
mtf "the bar: SpringBoard's front app at Home" MSBDLegacyEngines.x 's/\n        if \(!DMSMFrontWindowBundle\(\)\.length && DMSMIPadAtHome\(\)\) return nil;//'
mtf "the parts read DMActiveApp itself (no Home rule, no launch name)" MSBDLegacyEngines.x 's/\{ return DMActiveAppForParts\(\); \}/{ return DMActiveApp(); }/'
mtf "a Dock tap at Home: SpringBoard's front app" MSBDStagePlacement.x 's/SBApplication \*front = home \? nil : DMFrontApp\(\);/SBApplication *front = DMFrontApp();/'
mtf "a Dock tap at Home: the most recent stage" MSBDStagePlacement.x 's/id al = home \? nil : DMSMFrontStageOnDisplay\(identity\);/id al = DMSMFrontStageOnDisplay(identity);/'
mtf "an open request at Home asks about a stage not on screen" MSBDStagePlacement.x 's/!DMSMIPadAtHome\(\) && DMFrontApp\(\)\) \{/DMFrontApp()) {/'
mtf "the helper put into the stage-on-display helper (the TV's and DMSMFrontStage's stage lost)" MSBDStageModel.x 's/if \(shown\) return shown; \}\n/if (shown) return shown; if (DMSMIPadAtHome()) return nil; }\n/'
[ $fails = 0 ] && echo "test-smathome: all checks pass" || { echo "test-smathome: checks FAILED"; exit 1; }
