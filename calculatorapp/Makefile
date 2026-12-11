TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless

# (1.8.9.9) Signed with macOS's codesign as msbdeject and msbdcharge are (iPadOS 15 and later need the entitlements in DER form too), with its
# bundle id as the signing identifier (Theos signs a temporary file, whose name became the identifier) and one entitlement: no data container
# (com.apple.private.security.no-container: uicache registers it without one, so nothing of it stays behind when it is unregistered; a test build left an
# empty container behind).
TARGET_CODESIGN = codesign

include $(THEOS)/makefiles/common.mk

# 1.8.9.9 (F43): our Calculator for iPadOS 15-17 (engine/CalcShip.h). A real app with its own bundle id (no data container), staged next to the
# parts (never under /Applications in the package); the postinst registers a copy on 15-17 only (layout/DEBIAN/postinst). The engine and the
# app are shared with an iOS 9 port (one source tree), built here for arm64; they keep a few calls iPadOS 13+ marks deprecated.
APPLICATION_NAME = Calculator
Calculator_FILES = engine/cdec.c engine/calc.c app/C9Views.m app/C9App.m
Calculator_CFLAGS = -fobjc-arc -Wall -Werror -Wno-deprecated-declarations -Iapp -Iengine
Calculator_FRAMEWORKS = UIKit CoreGraphics QuartzCore
Calculator_INSTALL_PATH = /usr/lib/MacStatusBarAndDock
Calculator_CODESIGN_FLAGS = -f -s - -i com.besiktasliseba.calculator --entitlements entitlements.plist --generate-entitlement-der

include $(THEOS_MAKE_PATH)/application.mk
