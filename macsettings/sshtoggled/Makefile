TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

# 1.8.9.7 Advanced Diagnostics (common/AdvDiag.h, hold switch MSBD_ADVDIAG_SHIPPED): System Address-Space Health's reading (AsidReading.h)
# needs com.apple.private.memoryinfo, as zprint has. While the feature ships the helper is signed with it (entitlements.plist), with macOS's own
# codesign as msbdeject and msbdcharge are (iPadOS 15 and later run an executable with entitlements only when its signature carries them in DER
# form as well, which this Mac's ldid does not write). Held (0): signed as before, no entitlements.
MSBD_ADVDIAG := $(shell grep -qE '^.define MSBD_ADVDIAG_SHIPPED 1' ../../common/AdvDiag.h && echo 1)
ifeq ($(MSBD_ADVDIAG),1)
TARGET_CODESIGN = codesign
endif

include $(THEOS)/makefiles/common.mk

TOOL_NAME = sshtoggled
sshtoggled_FILES = main.m
sshtoggled_CFLAGS = -Wall -fobjc-arc
sshtoggled_LDFLAGS = -Wl,-exported_symbol,__mh_execute_header   # (its functions' names stay out of the package)
sshtoggled_FRAMEWORKS = Foundation CoreFoundation
sshtoggled_INSTALL_PATH = /usr/libexec
ifeq ($(MSBD_ADVDIAG),1)
sshtoggled_CODESIGN_FLAGS = -f -s - --entitlements entitlements.plist --generate-entitlement-der
endif

include $(THEOS_MAKE_PATH)/tool.mk
