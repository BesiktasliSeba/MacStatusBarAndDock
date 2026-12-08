// BundledPath.h -- which processes the loader gives the app-side parts (loader/Loader.c; memory audit 1 Nov 2026, code review 2 Nov, per-process
// part manifest in 1.8.9.3). Plain C: tools/test-bundledpath.sh and tools/test-loaderparts.sh.
// The Bundles filter com.apple.UIKit matches every process that has UIKit loaded, and many daemons link it without ever starting an app
// (runningboardd, mediaserverd, locationd, CommCenter, a DriverKit HID driver: 50 of 59 such processes on the M1). The app-side parts are for
// processes whose executable is inside a bundle: apps and SpringBoard (.app), app extensions (.appex: an app's PlugIns or Extensions, iOS's own,
// ExtensionKit's /System/Library/ExtensionKit/Extensions) and XPC services (.xpc: WebKit's GPU process plays Safari's web audio) -- wherever the
// bundle lives: /Applications, the app containers, /var/jb, a cryptex (Safari and WebKit come from one on 16+: /private/preboot/Cryptexes/App/...,
// /System/Cryptexes/...). Never a bare daemon (/usr/libexec, /usr/sbin, a framework's Support folder, a name like com.apple.appleseed...), a
// DriverKit driver (.dext) or anything without a path.
#pragma once
#include <stdint.h>
#include <string.h>
#ifdef __APPLE__
#include <dlfcn.h>
#endif

static inline int MSBDPathHas(const char *path, const char *part) { return path && part && strstr(path, part) != NULL; }
static inline int MSBDPathEndsWith(const char *s, const char *suf) {
    if (!s || !suf) return 0;
    size_t a = strlen(s), b = strlen(suf);
    return a >= b && strcmp(s + a - b, suf) == 0;
}
// The executable is inside an .app, .appex or .xpc bundle (the bundle's folder name and a slash: never a name that merely starts with ".app").
static inline int MSBDBundledProcess(const char *path) {
    return MSBDPathHas(path, ".app/") || MSBDPathHas(path, ".appex/") || MSBDPathHas(path, ".xpc/");
}
// An app extension (widgets, keyboards, share sheets, posters): no MixAudio there -- it would only pay for AVFoundation (an audio audit),
// with one exception: on iPadOS 17-18 WebKit's GPU process (which plays Safari's web audio) moved from com.apple.WebKit.GPU.xpc to ExtensionKit's
// GPUExtension.appex (com.apple.WebKit.GPU). It gets MixAudio alone and zero UI parts.
static inline int MSBDAppExtension(const char *path) { return MSBDPathHas(path, ".appex/"); }
static inline int MSBDWebKitGPUProcess(const char *path, const char *bid) {
    if (!MSBDAppExtension(path)) return 0;
    if (MSBDPathHas(path, "/GPUExtension.appex/")) return 1;
    return bid && strcmp(bid, "com.apple.WebKit.GPU") == 0;
}

// Extension points that present an interactive UIKit view controller where keyboard / bridge / navigation-bar parts apply.
// Non-UI extension points (widgets, posters, intents, notifications, fileprovider-nonui, quicklook.thumbnail, spotlight.import,
// cache_delete, AudioUnit, ExtensionKit WebContent/Networking/GPU, ...) get zero UI parts.
static inline int MSBDInteractiveUIExtensionPoint(const char *ext) {
    if (!ext || !ext[0]) return 1;   // fail-open when NSExtensionPointIdentifier could not be read
    static const char *const kUIExt[] = {
        "com.apple.ui-services",
        "com.apple.share-services",
        "com.apple.keyboard-service",
        "com.apple.photo-editing",
        "com.apple.fileprovider-ui",
        "com.apple.intents-ui-service",
        "com.apple.message-payload-provider",
        "com.apple.quicklook.preview",
        "com.apple.Safari.web-extension",
    };
    for (size_t i = 0; i < sizeof(kUIExt) / sizeof(kUIExt[0]); i++) {
        if (strcmp(ext, kUIExt[i]) == 0) return 1;
    }
    if (MSBDPathEndsWith(ext, "-ui")) return 1;   // credential-provider-ui, account-authentication-modification-ui, message-filter-ui
    return 0;
}

// Per-process part manifest for kUIKit payloads:
//  - part: payload name ("BrightnessKeyTweak", "GraveEscapeTweak", "MacAppBridge", "MacLargeTitles", "MixAudio", "TabMuteTweak")
//  - path: _NSGetExecutablePath
//  - bid:  CFBundleIdentifier ("" if unknown)
//  - ext:  NSExtensionPointIdentifier for .appex ("" if not an extension or unread)
// MixAudio goes exactly where 1.8.9.2 put it: every bundled process (apps, SpringBoard, Apple's daemons packaged as apps, XPC services) except an
// app extension (Loader.c also leaves it out with Use Stock Status Bar). In 1.8.9.3's device tests on iPadOS 15 to 18, a look at the app's own
// Mach-O for audio frameworks ("links no audio": no MixAudio) took it from Apple apps that play sound -- Settings, Safari and its WebKit
// services, Messages, Camera, Photos -- whose audio sits two or more links away. No narrower rule is proven on the real binaries of every
// iPadOS, so there is none: MixAudio.x's own MAExcludedProcess() keeps it idle where it does not belong (SpringBoard, the call apps), as in
// 1.8.9.2.
static inline int MSBDPartWantedInProcess(const char *part, const char *path, const char *bid, const char *ext) {
    if (!part || !path || !MSBDBundledProcess(path)) return 0;
    if (strcmp(part, "MixAudio") == 0) return !MSBDAppExtension(path) || MSBDWebKitGPUProcess(path, bid);
    const char *b = bid ? bid : "";
    const char *e = ext ? ext : "";

    // Background daemons packaged as framework .app bundles (imagent.app, sociallayerd.app, IMAutomaticHistoryDeletionAgent.app)
    // and SpringBoard's offscreen WidgetRenderer_Default.app never host user windows, keyboards, or app audio.
    if (MSBDPathHas(path, "/PrivateFrameworks/") && MSBDPathHas(path, ".app/") && !MSBDAppExtension(path) && !MSBDPathHas(path, ".xpc/")) return 0;
    if (strcmp(b, "com.apple.chrono.WidgetRenderer-Default") == 0 || MSBDPathHas(path, "/WidgetRenderer_Default.app/")) return 0;

    // XPC services (WebKit's, a framework's helpers): none of the UI parts (MixAudio: above).
    if (MSBDPathHas(path, ".xpc/")) return 0;

    // App extensions (.appex): skip Reynard's helper processes, ExtensionKit WebKit helpers, and all non-UI extension points.
    if (MSBDAppExtension(path)) {
        if (MSBDPathHas(path, "/Reynard Helper.appex/") || strcmp(b, "com.minh-ton.Reynard.Helper") == 0) return 0;
        if (MSBDPathHas(path, "/WebContentExtension.appex/") || MSBDPathHas(path, "/NetworkingExtension.appex/") || MSBDPathHas(path, "/GPUExtension.appex/") || MSBDWebKitGPUProcess(path, b)) return 0;
        if (!MSBDInteractiveUIExtensionPoint(e)) return 0;
    }

    // MacLargeTitles only touches com.apple.* stock apps (and SpringBoard to publish its switch), never Notes or third-party apps.
    if (strcmp(part, "MacLargeTitles") == 0) {
        if (strcmp(b, "com.apple.mobilenotes") == 0) return 0;
        if (b[0] != '\0') return strncmp(b, "com.apple.", 10) == 0;
        return MSBDPathHas(path, "/Applications/") || MSBDPathHas(path, "/System/");
    }

    return 1;
}

#ifdef __APPLE__
// Reads CFBundleIdentifier (and NSExtensionPointIdentifier for .appex bundles) through symbols already present
// in every UIKit process, so Loader.c links zero extra frameworks and touches zero Objective-C classes.
static inline void MSBDReadMainBundleInfo(const char *path, char *bid, size_t bidCap, char *ext, size_t extCap) {
    if (bid && bidCap) bid[0] = '\0';
    if (ext && extCap) ext[0] = '\0';
    typedef const void *CFRef;
    CFRef (*getMain)(void) = (CFRef (*)(void))dlsym(RTLD_DEFAULT, "CFBundleGetMainBundle");
    CFRef (*getId)(CFRef) = (CFRef (*)(CFRef))dlsym(RTLD_DEFAULT, "CFBundleGetIdentifier");
    uint8_t (*getCStr)(CFRef, char *, long, uint32_t) = (uint8_t (*)(CFRef, char *, long, uint32_t))dlsym(RTLD_DEFAULT, "CFStringGetCString");
    unsigned long (*typeId)(CFRef) = (unsigned long (*)(CFRef))dlsym(RTLD_DEFAULT, "CFGetTypeID");
    unsigned long (*strType)(void) = (unsigned long (*)(void))dlsym(RTLD_DEFAULT, "CFStringGetTypeID");
    if (!getMain || !getId || !getCStr || !typeId || !strType) return;
    CFRef b = getMain();
    if (!b) return;
    unsigned long wantStr = strType();
    CFRef idRef = getId(b);
    if (idRef && bid && bidCap > 1 && typeId(idRef) == wantStr) {
        if (!getCStr(idRef, bid, (long)bidCap, 0x08000100u)) bid[0] = '\0';
    }
    if (!MSBDAppExtension(path) || !ext || extCap <= 1) return;
    CFRef (*getInfo)(CFRef) = (CFRef (*)(CFRef))dlsym(RTLD_DEFAULT, "CFBundleGetInfoDictionary");
    CFRef (*dictVal)(CFRef, CFRef) = (CFRef (*)(CFRef, CFRef))dlsym(RTLD_DEFAULT, "CFDictionaryGetValue");
    CFRef (*makeStr)(CFRef, const char *, uint32_t) = (CFRef (*)(CFRef, const char *, uint32_t))dlsym(RTLD_DEFAULT, "CFStringCreateWithCString");
    void (*cfRel)(CFRef) = (void (*)(CFRef))dlsym(RTLD_DEFAULT, "CFRelease");
    unsigned long (*dictType)(void) = (unsigned long (*)(void))dlsym(RTLD_DEFAULT, "CFDictionaryGetTypeID");
    if (!getInfo || !dictVal || !makeStr || !cfRel || !dictType) return;
    unsigned long wantDict = dictType();
    CFRef info = getInfo(b);
    if (!info || typeId(info) != wantDict) return;
    CFRef k1 = makeStr(NULL, "NSExtension", 0x08000100u);
    if (!k1) return;
    CFRef nsExt = dictVal(info, k1);
    cfRel(k1);
    if (!nsExt || typeId(nsExt) != wantDict) return;
    CFRef k2 = makeStr(NULL, "NSExtensionPointIdentifier", 0x08000100u);
    if (!k2) return;
    CFRef pt = dictVal(nsExt, k2);
    cfRel(k2);
    if (pt && typeId(pt) == wantStr) {
        if (!getCStr(pt, ext, (long)extCap, 0x08000100u)) ext[0] = '\0';
    }
}
#endif
