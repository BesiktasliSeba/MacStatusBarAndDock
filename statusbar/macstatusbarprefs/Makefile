TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = MacStatusBarPrefs

MacStatusBarPrefs_FILES = MSBRootListController.m MSBGoAppsController.m MSBAcknowledgementsController.m MSBWallpaperController.m MSBAppSizesController.m MSBMacLockScreenController.m MSBOptimizePerformanceController.m MSBRecentCrashesController.m MSBAdvancedDiagnosticsController.m MSBWebAppsController.m   # (MSBWebAppsController.m, 1.9.0 WA3: Settings > Web Apps; MSBAdvancedDiagnosticsController.m, 1.8.9.7: Advanced Diagnostics; MSBAppSizesController.m, 1.8.8: App Window Sizes; MSBOptimizePerformanceController.m + MSBRecentCrashesController.m, 1.8.9.2: Optimize Performance & Crash Reporter)
MacStatusBarPrefs_FRAMEWORKS = UIKit PhotosUI ImageIO UniformTypeIdentifiers   # (PhotosUI, ImageIO, UniformTypeIdentifiers: Desktop Picture's gallery and its pickers, MSBWallpaperController.m)
MacStatusBarPrefs_PRIVATE_FRAMEWORKS = Preferences
MacStatusBarPrefs_INSTALL_PATH = /Library/PreferenceBundles
MacStatusBarPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
