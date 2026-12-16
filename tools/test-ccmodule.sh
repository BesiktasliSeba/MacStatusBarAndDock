#!/bin/bash
# Mac test of RAM & CPU's place in Control Center's module lists (common/CCModuleList.h, test-ccmodule.m): our folder and identifier added once,
# in the list's own kind, nothing else touched; and where the tile puts its lines in a 2 x 1 and in a square tile (ccmodule/RAMCPULayout.h).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -framework CoreGraphics -o "$W/tcm" test-ccmodule.m
"$W/tcm" crash-fixtures/installed   # (the real lists of the test iPads: private, a SKIP without them)
# (1.7.0, KT) the offer on the tile drawn over Memory Magic's is asked once: Not Now is kept in our main preferences, which the package's removal
# leaves (so an update or a reinstall does not ask again), and a tap after it offers nothing
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "Not Now is kept (ramcpuOfferDeclined, our main preferences)" \
  "grep -q 'CFPreferencesSetValue(CFSTR(\"ramcpuOfferDeclined\"), kCFBooleanTrue, MSB_DOMAIN' ../statusbar/MSBDControlCenterToday.x"
check "a tap after Not Now offers nothing (checked before the offer)" \
  "awk '/^static void DMOfferRAMCPU\\(void\\)/{f=1} f&&/DMRAMCPUOfferDeclined\\(\\)/{print \"ok\"; exit} f&&/DMShowRAMCPUOffer\\(0\\)/{exit}' ../statusbar/MSBDControlCenterToday.x | grep -q ok"
check "the package's removal leaves our main preferences (the record stays for a reinstall)" \
  "! grep -n 'com.besiktasliseba.macstatusbar.plist' ../layout/DEBIAN/postrm ../layout/DEBIAN/prerm"
check "the debug-only fake list never reaches a release build" \
  "awk '/^static void DMOfferRAMCPU\\(void\\)/{f=1} f&&/msb-ccoffer-fake/{print prev} f{prev=\$0} f&&/DMShowRAMCPUOffer\\(0\\)/{exit}' ../statusbar/MSBDControlCenterToday.x | grep -q '#if DEBUG'"
# (1.7.6 review S1) 18's gallery: RAM & CPU's app does not hang on the App Library's icon class (made only while Show in App Library is on); the
# status bar part says it names Activity Monitor's section by an exported function, and renames only that section
check "RAM & CPU's app is asked of the status bar part's exported function, not of the App Library's icon class" \
  "awk '/^static NSString \\*MSBDCCContainerFor\\(/{f=1} f&&/dlsym\\(RTLD_DEFAULT, kMSBDCCActivityMonitorSectionFn\\)/{a=1} f&&/DMALActivityMonitorIcon/{bad=1} f&&/^}/{exit} END{exit !(a && !bad)}' ../common/CCModuleRegister.h"
check "  ... that function is exported under the name asked for, and answers whether the gallery hook is in" \
  "grep -q '^#define kMSBDCCActivityMonitorSectionFn \"MSBDCCActivityMonitorSectionReady\"' ../common/CCModuleList.h && grep -q '__attribute__((visibility(\"default\"))) BOOL MSBDCCActivityMonitorSectionReady(void) { return gDMALGalleryReady; }' ../statusbar/MSBDSystemUtilities.m && grep -q 'gDMALGalleryReady = DMALHook(@\"SBHApplicationWidgetCollection\"' ../statusbar/MSBDSystemUtilities.m"
check "  ... set whatever Show in App Library says (DMALGalleryIconInit runs at SpringBoard's start, outside DMALApplyPref)" \
  "! awk '/^static void DMALApplyPref\\(/{f=1} f&&/gDMALGalleryReady|DMALGalleryIconInit/{print; exit} f&&/^}/{exit}' ../statusbar/MSBDSystemUtilities.m | grep -q . && grep -qE '(DMALGalleryIconInit|MSBDAppLibraryGalleryInit)\\(\\);' $W/m02/StatusBar.x"
check "a gallery section is named Activity Monitor only when it is Activity Monitor's (MSBDCCGallerySectionIsActivityMonitor)" \
  "awk '/^static id DMALCollIcon\\(/{f=1} f&&/MSBDCCGallerySectionIsActivityMonitor\\(/{print \"ok\"; exit} f&&/^}/{exit}' ../statusbar/MSBDSystemUtilities.m | grep -q ok"
check "1.9.0 (274): the Calculator control's hold switch is one line, on, and gates both its offer and its add by itself" \
  "[ \$(grep -c '^#define MSBD_CC_CALCULATOR_SHIPPED [01]' ../common/CCModuleList.h) = 1 ] && grep -q '^#define MSBD_CC_CALCULATOR_SHIPPED 1' ../common/CCModuleList.h && awk '/^#if MSBD_CC_CALCULATOR_SHIPPED\$/{f=1; next} f{print; exit}' ../common/CCModuleList.h | grep -q 'kMSBDCCCalculatorModuleID, kMSBDCCCalculatorModuleDir' && grep -q 'calc = MSBD_CC_CALCULATOR_SHIPPED && !DMCCAutoAddPref(kMSBDCCAutoAddCalcDone)' ../statusbar/MSBDControlCenterToday.x"
check "  ... its bundle: Apple's app-launch control (CCUIAppLauncherModule) for our Calculator's bundle id, 1 x 1, no app shortcuts" \
  "grep -q '^@interface MSBDCalculatorModule : CCUIAppLauncherModule' ../ccmodule/MSBDCalculatorModule.m && plutil -extract CCAssociatedBundleIdentifier raw ../ccmodule/CalculatorResources/Info.plist | grep -qx com.besiktasliseba.calculator && plutil -extract NSPrincipalClass raw ../ccmodule/CalculatorResources/Info.plist | grep -qx MSBDCalculatorModule && plutil -extract CFBundleIdentifier raw ../ccmodule/CalculatorResources/Info.plist | grep -qx com.besiktasliseba.macstatusbaranddock.calculator && plutil -extract CCSupportsApplicationShortcuts raw ../ccmodule/CalculatorResources/Info.plist | grep -qx false && plutil -extract CCSModuleSize.Portrait.Width raw ../ccmodule/CalculatorResources/Info.plist | grep -qx 1 && grep -q '^#define kMSBDCalculatorBundle @\"com.besiktasliseba.calculator\"' ../common/AppMenuRules.h"
check "  ... the app path it needs is the postinst's registered copy" \
  "grep -q '^#define kMSBDCCCalculatorAppPlist \"/var/jb/Applications/MacStatusBarCalculator.app/Info.plist\"' ../common/CCModuleList.h && grep -q 'CA=/var/jb/Applications/MacStatusBarCalculator.app' ../layout/DEBIAN/postinst"
check "  ... its glyph is Apple's Calculator control's own, read from the system bundle (nothing of Apple's shipped), the SF symbol only as fallback" \
  "grep -q 'bundleWithPath:@\"/System/Library/ControlCenter/Bundles/CalculatorModule.bundle\"' ../ccmodule/MSBDCalculatorModule.m && grep -q 'imageNamed:@\"AppIcon\" inBundle:apple' ../ccmodule/MSBDCalculatorModule.m && grep -q 'if (glyph) return glyph;' ../ccmodule/MSBDCalculatorModule.m && ! ls ../ccmodule/CalculatorResources | grep -q -i -e '\\.car\$' -e '\\.pdf\$'"
[ $fails = 0 ] && echo "test-ccmodule: offer wiring checks pass" || { echo "test-ccmodule: offer wiring checks FAILED"; exit 1; }
