TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = MacStatusBarSettings

MacStatusBarSettings_FILES = StatusBarSettingsRow.x SidebarRows18.x SidebarModel18.m SidebarHide18.m MSBDSettingsProbe.m
# (the translated texts of our pages in Settings: common/texts.mk)
MSBD_TEXTS_ROOT = ../..
include $(MSBD_TEXTS_ROOT)/common/texts.mk
MacStatusBarSettings_CFLAGS = -fobjc-arc $(MSBD_TEXTS_CFLAGS)
MacStatusBarSettings_FRAMEWORKS = UIKit
MacStatusBarSettings_PRIVATE_FRAMEWORKS = Preferences

include $(THEOS_MAKE_PATH)/tweak.mk
