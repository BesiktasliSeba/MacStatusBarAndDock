TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = MacPointer

MacPointer_FILES = MacPointer.x
# (the iPadOS 15 desktop on an external display: common/ext15.mk)
MSBD_EXT15_ROOT = ../..
include $(MSBD_EXT15_ROOT)/common/ext15.mk
MacPointer_CFLAGS = -fobjc-arc $(MSBD_EXT15_CFLAGS)

include $(THEOS_MAKE_PATH)/tweak.mk
