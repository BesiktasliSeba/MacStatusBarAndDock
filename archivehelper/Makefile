TARGET := iphone:clang:16.5:15.0
# Both kinds, as msbdeject: it reads what strangers wrote, and on an A12 and later arm64e guards its return addresses and function pointers.
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
# (macOS's own codesign: ejecthelper/Makefile says why)
TARGET_CODESIGN = codesign

include $(THEOS)/makefiles/common.mk

# Opens, lists and makes archives for Finder in a process of its own (common/ArchiveRule.h). libarchive: third_party/libarchive (BSD, its COPYING goes
# into the package), only the parts named by its folder's files; its functions that start other programs are left out (Engine.c).
TOOL_NAME = msbdarchive
msbdarchive_FILES = main.m Engine.c Names.c $(wildcard ../third_party/libarchive/*.c)
msbdarchive_CFLAGS = -Wall -I. -I../third_party/libarchive -I../third_party/liblzma -DPLATFORM_CONFIG_H='"msbd_la_config.h"' -ffunction-sections -fdata-sections -fstack-protector-strong -D_FORTIFY_SOURCE=2 -ftrivial-auto-var-init=zero
msbdarchive_OBJCFLAGS = -fobjc-arc
# (nobody asks a program for its functions by name: libarchive's names stay out of it)
msbdarchive_LDFLAGS = -Wl,-dead_strip -Wl,-exported_symbol,__mh_execute_header
msbdarchive_LIBRARIES = z bz2 lzma iconv
msbdarchive_FRAMEWORKS = Foundation CoreFoundation
msbdarchive_CODESIGN_FLAGS = -f -s - --entitlements entitlements.plist --generate-entitlement-der
msbdarchive_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/tool.mk
