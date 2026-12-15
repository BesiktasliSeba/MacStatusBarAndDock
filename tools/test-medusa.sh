#!/bin/bash
# Mac test of what SpringBoard is told when it asks whether an app can be resized (264, KT 14 Dec, M2 iPadOS 16.6; 264c review 268 F1 / F4 / F5;
# statusbar/MedusaRule.h, test-medusa.c), then the site: MSBDWindowCore.x's EngineMedusa hook asks the rule with the engine as read there, reads the app's Info.plist only
# when the answer depends on it, and the group is installed at SpringBoard's start (MSBDCoreInit.x) with its kill switch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/tmed" test-medusa.c
"$W/tmed"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
C=../statusbar/MSBDWindowCore.x
hook() { awk '/^%group EngineMedusa$/{f=1} f{print} f && /^%end$/ && ++n==2 {exit}' "$C"; }
check "the hook asks the rule (the Mac test runs the same code)" \
  "grep -q '^#include \"MedusaRule.h\"' $C && hook | grep -q 'BOOL r = MSBDMedusaAnswer(orig, (int)e, sm, canBeWindow) ? YES : NO;' && hook | grep -q '^    return r;$'"
check "  ... with the engine as read there: DMActiveEngine and the Stage Manager engine (DMSMEngine)" \
  "hook | grep -q 'DMEngine e = DMActiveEngine();' && hook | grep -q 'int sm = DMSMEngine()'"
check "  ... the app's Info.plist read only when the answer depends on it, on the main thread only (264c F5)" \
  "hook | grep -q 'if (MSBDMedusaNeedsAppCheck(orig, (int)e, sm) && pthread_main_np()) {'"
check "  ... a NO is turned only when UIRequiresFullScreen is its only reason (264c F1: DMAppMedusaFlagOnly == 1) and the app is not full screen only" \
  "hook | grep -q 'canBeWindow = bundle.length && DMAppMedusaFlagOnly(bundle, &why) == 1 && !DMAppNeedsFullScreen(bundle);' && hook | grep -q 'int canBeWindow = 0;'"
S=../statusbar/StatusBar.x
plist() { awk '/^static int DMAppMedusaFlagOnly\(NSString \*bundleID, NSString \*\*why\) \{$/{f=1} f{print} f && /^}$/{exit}' "$S"; }
check "the Info.plist reader asks the rule (MSBDMedusaFlagIsOnlyReason) with the four conditions read there" \
  "grep -q '^#include \"MedusaRule.h\"' $S && plist | grep -q 'ans = MSBDMedusaFlagIsOnlyReason(requiresFull, mask, ipad, launch, hidden);'"
check "  ... the orientations from UISupportedInterfaceOrientations~ipad first, one bit per UIInterfaceOrientation (1 portrait .. 4 landscape left)" \
  "plist | grep -q 'info\[@\"UISupportedInterfaceOrientations~ipad\"\] ?: info\[@\"UISupportedInterfaceOrientations\"\]' \
   && plist | grep -q '@\"UIInterfaceOrientationPortrait\": @(1 << 1), @\"UIInterfaceOrientationPortraitUpsideDown\": @(1 << 2)' \
   && plist | grep -q '@\"UIInterfaceOrientationLandscapeRight\": @(1 << 3), @\"UIInterfaceOrientationLandscapeLeft\": @(1 << 4)'"
check "  ... UIDeviceFamily 2, a launch storyboard / storyboards / launch screen (~ipad first), UIRequiresFullScreen (~ipad first, DMInfoBool), SBAppTags hidden" \
  "plist | grep -q 'id fam = info\[@\"UIDeviceFamily\"\];' && plist | grep -q '@\"UILaunchStoryboardName~ipad\", @\"UILaunchStoryboardName\", @\"UILaunchStoryboards~ipad\", @\"UILaunchStoryboards\", @\"UILaunchScreen~ipad\", @\"UILaunchScreen\"' \
   && plist | grep -q 'int requiresFull = DMInfoBool(info, @\"UIRequiresFullScreen\");' && plist | grep -q 'int hidden = \[tags isKindOfClass:\[NSArray class\]\] && \[(NSArray \*)tags containsObject:@\"hidden\"\];'"
check "  ... an unreadable Info.plist is -1 (NO kept) and read again only after 5 s, not at every question (264c F4)" \
  "plist | grep -q 'int ans = -1; NSString \*read = @\"Info.plist not readable\";' && plist | grep -q 'CACurrentMediaTime() - \[known\[1\] doubleValue\] < 5.0'"
check "  ... reached from MSBDWindowCore.x through its core trampoline" \
  "grep -q '^#define DMAppMedusaFlagOnly MSBDWinCore_DMAppMedusaFlagOnly$' ../statusbar/MSBDWindowCoreCore.h \
   && grep -q '^MSBD_INTERNAL int MSBDWinCore_DMAppMedusaFlagOnly(NSString \*bundleID, NSString \*\*why) { return DMAppMedusaFlagOnly(bundleID, why); }$' ../statusbar/MSBDWindowCoreCoreImpl.h"
check "the rule's engine numbers are StatusBar.x's DMEngine (none 0, MilkyWay4 1, Aerial 2, Zetsu 3)" \
  "grep -q 'typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;' ../statusbar/MSBDWindowCore.h \
   && grep -q 'kMSBDMedusaEngineNone = 0, kMSBDMedusaEngineMilkyWay = 1, kMSBDMedusaEngineAerial = 2, kMSBDMedusaEngineZetsu = 3' ../statusbar/MedusaRule.h"
check "the group goes in at SpringBoard's start, every engine (kill switch /tmp/msb-nomedusa)" \
  "grep -q 'if (!DMTestFlag(\"/tmp/msb-nomedusa\") && !DMCtorSkip(\"medusa\")) MSBDWin_EngineMedusaInit();' ../statusbar/MSBDCoreInit.x \
   && grep -q '^MSBD_INTERNAL void MSBDWin_EngineMedusaInit(void) { %init(EngineMedusa); }' $C"
check "the Stage Manager answer has its own debug kill switch (/tmp/msb-sm-nomedusa, read on every call)" \
  "hook | grep -q 'DMTestFlag(\"/tmp/msb-sm-nomedusa\")'"
[ $fails -eq 0 ] && echo "PASS  test-medusa.sh" || { echo "FAIL  test-medusa.sh"; exit 1; }
