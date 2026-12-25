TARGET := iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = SpringBoard Preferences
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = MacStatusBarCore

MacStatusBarCore_FILES = MSBDCoreInit.x StatusBar.x MSBDCrashReporter.m MSBDWebAppUnload.m MSBDWebAppDock.m MSBDWebAppHome.m MSBDWebAppLinks.m MSBDDownloadPlace.m MSBDIconZoom.m MSBDGenie.m MSBDTilePlace.m MSBDSystemUtilities.m MSBDDesktopNotes.m MSBDNativeWindowFinder.m MSBDSystemMenus.m MSBDMacSwitcher.m MSBDDisplayRegistry.m MSBDInputRouter.x MSBDControlCenterToday.x MSBDStageManager.x MSBDStageModel.x MSBDStagePlacement.x MSBDStageDragResize.x MSBDStageDesktops.x MSBDLegacyEngines.x MSBDWindowCore.x MSBDWindowState.x MSBDWindowChrome.x MSBDWindowMinimize.x MSBDForceQuit.x MSBDMenuBar.x MSBDMenuWindow.x MSBDAppMenusHost.x MSBDBarLook.x MSBDBarLayout.x MSBDBarAutoHide.x MSBDMenuBarSize.x MSBDMenuLooks.x ChargeQuiet.x Ext15Desktop.m
ifneq ($(FINALPACKAGE),1)
MacStatusBarCore_FILES += MSBDDebugTriggers.x
endif
# (1.8.7.7, GitHub #14: every hook keeps its own stack frame while the original runs -- no tail calls -- so a crash under one of our hooks shows
#  our code on the crashing stack, and the crash guard pins it on us and on the feature, CrashBlame.h / CrashFeature.h. Code generation only.)
# (Wave 2 Step 0a: symbols are hidden unless marked. Cross-part exports: MSBD_EXPORT (common/CrossPartAPI.h, tools/check-crosspart-exports.py);
#  the plain symbols published 1.8.9.5.1 exported: MSBD_PUBLISHED_EXPORT. -ftype-visibility=default keeps the Objective-C classes exported
#  exactly as published (type visibility; plain C functions and variables follow -fvisibility=hidden). -Werror=objc-method-access: a message no declaration answers fails the
#  build even where a file turns warnings down; -fno-common: one definition per global, as the default since clang 11.)
# (the iPadOS 15 desktop on an external display: common/ext15.mk)
MSBD_EXT15_ROOT = ..
include $(MSBD_EXT15_ROOT)/common/ext15.mk
MacStatusBarCore_CFLAGS = -fobjc-arc -fno-optimize-sibling-calls -DMSBD_CORE_SHARED_STATE=1 -fvisibility=hidden -Xclang -ftype-visibility=default -Werror=objc-method-access -fno-common $(MSBD_EXT15_CFLAGS)
MacStatusBarCore_PRIVATE_FRAMEWORKS = BackBoardServices
MacStatusBarCore_FRAMEWORKS = NetworkExtension UniformTypeIdentifiers ImageIO CoreSpotlight AudioToolbox IOKit   # (PDFKit, AVKit, AVFoundation: opened by Finder at first use, Finder.h DMFinderClass; AudioToolbox: the Trash emptied sound, SpringBoard has it loaded anyway)

SUBPROJECTS += macstatusbarprefs macstatusbarsettings macpointer

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
