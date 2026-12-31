TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard Preferences

include $(THEOS)/makefiles/common.mk
include common/ext15.mk
# The translated texts of our pages in Settings (common/Texts.h): the tables are made while packaging (internal-stage below, tools/make-texts.py).
MSBD_TEXTS_ROOT = .
include $(MSBD_TEXTS_ROOT)/common/texts.mk

# The two lines Choicy / iCleaner Pro show: small loaders (loader/Loader.c) for the parts ("payloads") built by the subprojects below.
TWEAK_NAME = MacStatusBar MacDock
MacStatusBar_FILES = loader/Loader.c
# The version the parts carry (the crash guard's record, BuildInfo.txt): control's Version. A dev build gives its own as a make argument --
# gmake package MSBD_BUILD_VERSION=1.8.4~x07 --, which overrides this line; one in the environment does not (verify-release.sh compares them).
MSBD_BUILD_VERSION := $(shell sed -n 's/^Version: //p' control)
MacStatusBar_CFLAGS = -DMSBD_LINE_DOCK=0 -DMSBD_BUILD_VERSION='"$(MSBD_BUILD_VERSION)"'
MacDock_FILES = loader/Loader.c
MacDock_CFLAGS = -DMSBD_LINE_DOCK=1 -DMSBD_BUILD_VERSION='"$(MSBD_BUILD_VERSION)"'

# The crash guard's helper (common/CrashGuard.h): judges a SpringBoard crash report with Foundation, which the loaders do not link. Opened by the
# guard only when it has to; never loaded as a part.
LIBRARY_NAME = MacCrashBlame
MacCrashBlame_FILES = loader/CrashBlameHelper.m loader/CrashFeatureHelper.m
MacCrashBlame_CFLAGS = -fobjc-arc
MacCrashBlame_FRAMEWORKS = Foundation
MacCrashBlame_INSTALL_PATH = /usr/lib/MacStatusBarAndDock

# The crash guard's one-time notice (loader/CrashNotice.m): a stock alert on the Home Screen after the guard acted. No hooks; SpringBoard's loaders
# open it only while an unshown guard record exists (also when the guard turned the tweak off). Never loaded as a part.
LIBRARY_NAME += MacCrashNotice
MacCrashNotice_FILES = loader/CrashNotice.m
MacCrashNotice_CFLAGS = -fobjc-arc
MacCrashNotice_FRAMEWORKS = Foundation UIKit
MacCrashNotice_INSTALL_PATH = /usr/lib/MacStatusBarAndDock

# Debug builds only: the smoothness audit's frame-hitch / main-thread stall probe (loader/PerfProbe.m), opened by the loaders only while
# /tmp/msb-perfprobe exists. Never in a published package; MSBD_PERFPROBE=1 adds it to a FINALPACKAGE=1 build for measuring the release code
# itself (a measurement build, not for publishing).
ifneq ($(FINALPACKAGE),1)
MSBD_PERFPROBE = 1
endif
ifeq ($(MSBD_PERFPROBE),1)
LIBRARY_NAME += MacPerfProbe
MacPerfProbe_FILES = loader/PerfProbe.m
MacPerfProbe_CFLAGS = -fobjc-arc
MacPerfProbe_FRAMEWORKS = Foundation QuartzCore
MacPerfProbe_INSTALL_PATH = /usr/lib/MacStatusBarAndDock
MacStatusBar_CFLAGS += -DMSBD_PERFPROBE=1
MacDock_CFLAGS += -DMSBD_PERFPROBE=1
endif

# Each part keeps its own project (it used to be a tweak of its own); they are moved out of the tweak folder when packaged.
SUBPROJECTS += statusbar macsettings dock appbridge mixaudio forcequitmenu graveescape tabmute volumeglobe brightnesskey spotlight prewarmblock ccmodule installanyway
# The Dock's Trash ejects a drive dropped on it through this helper (it has StorageKit's eject entitlement; SpringBoard does not): ejecthelper/.
SUBPROJECTS += ejecthelper
# Finder's archives (zip, rar, 7z, tar ...) are read and made in a process of its own: archivehelper/ with third_party/libarchive.
SUBPROJECTS += archivehelper
# The Charge Limit's job (launchd com.besiktasliseba.chargelimit, root): holds the battery at the limit set in Settings: chargehelper/.
SUBPROJECTS += chargehelper
# Settings > Displays > Rotation, iPadOS 16 to 18: turns the motion of mice and trackpads while a display stands turned: tvpointerhelper/.
SUBPROJECTS += tvpointerhelper
# The LNPopupController race guard alone, for the package managers built on that library (Sileo, Zebra), which get no other part: popupguard/.
SUBPROJECTS += popupguard
# 1.8.9.9 (F43): our Calculator for iPadOS 15-17 (calculatorapp/: an app staged next to the parts, registered by the postinst on 15-17 only).
# Its hold switch MSBD_CALCULATOR_SHIPPED (calculatorapp/engine/CalcShip.h) decides whether it is built and packaged at all.
MSBD_CALC := $(shell sed -n 's/^\#define MSBD_CALCULATOR_SHIPPED \([01]\).*/\1/p' calculatorapp/engine/CalcShip.h)
ifeq ($(MSBD_CALC),1)
SUBPROJECTS += calculatorapp
endif
# 1.9.0 (F9, WA3): Web Apps. Its hold switch MSBD_WEBAPPS_SHIPPED (common/WebAppsRule.h) decides whether its share -- the site mode app layer
# as a template, the engine's file lists, the signing entitlements (tools/stage-webapps.py from webapps/applayer, the pinned CI zip) -- is
# staged next to the parts. Its root tool (webapps/helper) is built either way: a held build needs it to delete the web apps an earlier build
# made (postinst uninstall-all; review 282 W3). The engine itself is never in the package (downloaded on the first web app).
MSBD_WA := $(shell sed -n 's/^\#define MSBD_WEBAPPS_SHIPPED \([01]\).*/\1/p' common/WebAppsRule.h)
SUBPROJECTS += webapps/helper

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/library.mk
include $(THEOS_MAKE_PATH)/aggregate.mk

PAYLOADS = BrightnessKeyTweak DockMagnification DockMagnificationSettings ForceQuitMenu GraveEscapeTweak MacAddToFolder MacAppBridge MacAppSizeMenu MacCCGrabber \
           MacEthernetFix MacFolderMenu MacHomeBar MacIconLabels MacLargeTitles MacLockScreen MacLockStatusBar MacPageDots MacPointer MacSettings MacSettingsBadge \
           MacSpotlight MacStatusBarCore MacStatusBarSettings MixAudio TabMuteTweak VolumeGlobeTweak PrewarmBlockTweak MacPopupGuard

# BuildInfo.txt (next to the parts): the commit this package was built from, whether the tree had uncommitted changes, whether it is a debug build.
# tools/verify-release.sh compares it with the tree, so a stale or debug package is never published by mistake.
# The crash guard's step 1b map (common/CrashStep.h): which feature a crash address in a part belongs to, from the build's debug symbols
# (tools/make-crashmap.py, tools/crashmap-rules.txt); shipped as CrashMap.txt next to the parts, read only after crashes that count.
# Only the two loaders stay in the tweak folder; every part goes to usr/lib/MacStatusBarAndDock (not a tweak folder, so no Choicy/iCleaner line of its own).
# Install Anyway's part for installd (1.9.4) goes there too, with its filter plist: the root helper copies both into the tweak folder at its first use.
# The prewarm block's build ID in the part packaged must be the one its sources and this build kind make (common/PrewarmPartID.h): an install
# leaves dasd running when the ID is the one dasd's block was built with, so a wrong ID would keep an old block there.
# The window API V1 (statusbar/WindowAPI.h, 1.8.3: KeyPilot's bridge) must stay exported from MacStatusBarCore under its names, in both slices:
# KeyPilot finds the three functions by name (dlopen RTLD_NOLOAD + dlsym), so a build without them fails here. grep reads nm's whole output
# (no -q): Theos runs a recipe under set -o pipefail when it shows the commands (messages=yes), and a grep -q that left at the first match made
# nm's next write die of SIGPIPE, so the check failed at random with the names there (B79). No reader in these pipes may leave early.
internal-stage::
	$(ECHO_NOTHING)set -e; T="$(THEOS_STAGING_DIR)"; D="$$T/Library/MobileSubstrate/DynamicLibraries"; P="$$T/usr/lib/MacStatusBarAndDock"; \
	mkdir -p "$$P"; \
	mkdir -p "$$P/third_party/KeyPilot"; cp -f third_party/KeyPilot/LICENSE "$$P/third_party/KeyPilot/LICENSE"; \
	mkdir -p "$$P/third_party/libarchive"; cp -f third_party/libarchive/COPYING "$$P/third_party/libarchive/COPYING"; \
	for n in $(PAYLOADS); do mv -f "$$D/$$n.dylib" "$$P/$$n.dylib"; rm -f "$$D/$$n.plist"; done; \
	mv -f "$$D/MacInstallAnyway.dylib" "$$D/MacInstallAnyway.plist" "$$P/"; \
	left=$$(ls "$$D" | grep -v -E '^(MacStatusBar|MacDock)\.(dylib|plist)$$' || true); [ -z "$$left" ] || { echo "unexpected files in the tweak folder: $$left"; exit 1; }; \
	MSBD_CRASHMAP_EXT15=$(MSBD_EXT15) python3 tools/make-crashmap.py tools/crashmap-rules.txt "$(THEOS_OBJ_DIR)" "$$P" . "$$P/CrashMap.txt"; \
	want=$$(tools/prewarm-part-id.sh prewarmblock $(if $(findstring DEBUG,$(_THEOS_ON_SCHEMA)),d,r)); \
	got=$$(strings -a "$$P/PrewarmBlockTweak.dylib" | sed -n 's/^.*msbd-dasd-part:\([0-9a-f]\{16\}\).*$$/\1/p' | sort -u); \
	[ -n "$$want" ] && [ "$$got" = "$$want" ] || { echo "the prewarm block's build ID is '$$got', this tree and build kind make '$$want' (common/PrewarmPartID.h)"; exit 1; }; \
	for s in MSBDKeyPilotLayoutV1 MSBDKeyPilotHomeV1 MSBDKeyPilotHomeEnvironmentV1; do for a in arm64 arm64e; do \
	  perl -e 'alarm 60; exec @ARGV' -- xcrun nm -gU -arch $$a "$$P/MacStatusBarCore.dylib" | grep " T _$$s$$" > /dev/null || { echo "the window API's $$s is not exported from MacStatusBarCore ($$a): KeyPilot finds it by that name (statusbar/WindowAPI.h)"; exit 1; }; \
	done; done; \
	python3 -I tools/check-crosspart-exports.py . "$$P"; \
	[ ! -e "$$T/Applications" ] || { echo "nothing of ours goes under /Applications in the package: the Calculator is staged next to the parts (F43)"; exit 1; }; \
	if [ "$(MSBD_CALC)" = 1 ]; then [ -x "$$P/Calculator.app/Calculator" ] && [ -f "$$P/Calculator.app/Info.plist" ] || { echo "the Calculator app is missing next to the parts (F43, calculatorapp/)"; exit 1; }; fi; \
	[ -x "$$T/usr/libexec/msbdwebapp" ] || { echo "the web app tool is missing (webapps/helper; a held build needs it too, to delete web apps)"; exit 1; }; \
	if [ "$(MSBD_WA)" = 1 ]; then rm -rf "$$P/WebApps"; python3 -I tools/stage-webapps.py webapps/applayer "$$P/WebApps"; \
	else [ ! -e "$$P/WebApps" ] || { echo "Web Apps is held: the web app share is in the package"; exit 1; }; fi; \
	if [ "$(MSBD_TEXTS)" = 1 ]; then python3 -I tools/make-texts.py "$$P/Texts" $(MSBD_TEXT_LANGUAGES); \
	else [ ! -e "$$P/Texts" ] || { echo "MSBD_TEXTS=0, but a table of translated texts is in the package"; exit 1; }; fi; \
	{ echo "commit $$(git rev-parse HEAD 2>/dev/null || echo unknown)"; \
	  echo "dirty $$(if [ -n "$$(git status --porcelain --untracked-files=no 2>/dev/null)" ]; then echo 1; else echo 0; fi)"; \
	  echo "debug $(if $(findstring DEBUG,$(_THEOS_ON_SCHEMA)),1,0)"; echo "version $(MSBD_BUILD_VERSION)"; } > "$$P/BuildInfo.txt"$(ECHO_END)

# A release package is packed again with settings made for arm64 code: about 150 KB less to download, the same files (tools/pack-tighter.py). A debug
# build is packed quickly and stays so.
ifeq ($(findstring DEBUG,$(_THEOS_ON_SCHEMA)),)
after-package::
	$(ECHO_NOTHING)python3 -I tools/pack-tighter.py "$(_THEOS_DEB_PACKAGE_FILENAME)"$(ECHO_END)
endif
