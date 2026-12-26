TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

# Signed with macOS's own codesign, ad hoc, as msbdeject is: iPadOS 15 and later run an executable with entitlements only when its signature
# carries them in DER form as well (ejecthelper/Makefile).
TARGET_CODESIGN = codesign

include $(THEOS)/makefiles/common.mk

# msbdwebapp (1.9.0 F9, WA3): Web Apps' root tool, run by the root helper for Settings' requests and by the package's scripts (main.m).
TOOL_NAME = msbdwebapp
msbdwebapp_FILES = main.m
msbdwebapp_CFLAGS = -Wall -fobjc-arc
msbdwebapp_LDFLAGS = -Wl,-exported_symbol,__mh_execute_header   # (its functions' names stay out of the package)
msbdwebapp_FRAMEWORKS = Foundation CoreFoundation CoreGraphics CoreText ImageIO MobileCoreServices
msbdwebapp_LIBRARIES = z
msbdwebapp_CODESIGN_FLAGS = -f -s - --entitlements entitlements.plist --generate-entitlement-der
msbdwebapp_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/tool.mk
