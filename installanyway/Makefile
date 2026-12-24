TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

# Finder's Install Anyway (1.9.4), for installd. Staged next to the parts with its filter plist, never in the tweak folder: the root helper puts it
# there at the first confirmed Install Anyway (common/InstallAnyway.h). No INSTALL_TARGET_PROCESSES: an install of the package leaves installd be.
TWEAK_NAME = MacInstallAnyway

MacInstallAnyway_FILES = InstallAnyway.m
MacInstallAnyway_CFLAGS = -fobjc-arc -fno-optimize-sibling-calls
MacInstallAnyway_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
