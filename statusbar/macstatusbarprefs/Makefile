TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = MacStatusBarPrefs

MacStatusBarPrefs_FILES = MSBRootListController.m MSBGoAppsController.m MSBAcknowledgementsController.m MSBWallpaperController.m MSBAppSizesController.m MSBMacLockScreenController.m MSBOptimizePerformanceController.m MSBRecentCrashesController.m MSBAdvancedDiagnosticsController.m MSBWebAppsController.m MSBDisplaysController.m MSBDisplaysCells.m   # (MSBDisplaysController.m + MSBDisplaysCells.m, 1.9.5: Settings > Displays; MSBWebAppsController.m, 1.9.0 WA3: Settings > Web Apps; MSBAdvancedDiagnosticsController.m, 1.8.9.7: Advanced Diagnostics; MSBAppSizesController.m, 1.8.8: App Window Sizes; MSBOptimizePerformanceController.m + MSBRecentCrashesController.m, 1.8.9.2: Optimize Performance & Crash Reporter)
MacStatusBarPrefs_FRAMEWORKS = UIKit QuartzCore PhotosUI ImageIO UniformTypeIdentifiers   # (PhotosUI, ImageIO, UniformTypeIdentifiers: Desktop Picture's gallery and its pickers, MSBWallpaperController.m)
MacStatusBarPrefs_PRIVATE_FRAMEWORKS = Preferences
MacStatusBarPrefs_INSTALL_PATH = /Library/PreferenceBundles
# (the iPadOS 15 desktop on an external display: common/ext15.mk)
MSBD_EXT15_ROOT = ../..
include $(MSBD_EXT15_ROOT)/common/ext15.mk
# (the translated texts of our pages in Settings: common/texts.mk)
MSBD_TEXTS_ROOT = ../..
include $(MSBD_TEXTS_ROOT)/common/texts.mk
MacStatusBarPrefs_CFLAGS = -fobjc-arc $(MSBD_TEXTS_CFLAGS) $(MSBD_EXT15_CFLAGS)

include $(THEOS_MAKE_PATH)/bundle.mk
