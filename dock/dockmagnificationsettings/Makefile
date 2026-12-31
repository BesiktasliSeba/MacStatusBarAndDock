TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DockMagnificationSettings

DockMagnificationSettings_FILES = DockSettingsRow.x
# (the translated texts of our pages in Settings: common/texts.mk)
MSBD_TEXTS_ROOT = ../..
include $(MSBD_TEXTS_ROOT)/common/texts.mk
DockMagnificationSettings_CFLAGS = -fobjc-arc $(MSBD_TEXTS_CFLAGS)
DockMagnificationSettings_FRAMEWORKS = UIKit
DockMagnificationSettings_PRIVATE_FRAMEWORKS = Preferences

include $(THEOS_MAKE_PATH)/tweak.mk
