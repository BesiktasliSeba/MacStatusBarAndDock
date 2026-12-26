TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

# Signed with macOS's own codesign, ad hoc, entitlements in DER form too (ejecthelper/Makefile).
TARGET_CODESIGN = codesign

include $(THEOS)/makefiles/common.mk

# The motion of mice and trackpads on an extended display that stands turned (Settings > Displays > Rotation, iPadOS 16 to 18; main.c). Runs only while one
# does: started and ended by the root helper (macsettings/sshtoggled/TVPointer.h). Its entitlements: iPadOS's own for a client that passes events on.
TOOL_NAME = msbdtvpointer
msbdtvpointer_FILES = main.c
msbdtvpointer_CFLAGS = -Wall -Wextra
msbdtvpointer_LDFLAGS = -Wl,-exported_symbol,__mh_execute_header   # (its functions' names stay out of the package)
msbdtvpointer_FRAMEWORKS = CoreFoundation IOKit
msbdtvpointer_CODESIGN_FLAGS = -f -s - --entitlements entitlements.plist --generate-entitlement-der
msbdtvpointer_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/tool.mk
