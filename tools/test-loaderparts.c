// test-loaderparts.c -- Mac test of BundledPath.h's per-process part manifest (1.8.9.3) and MixAudio's placement, which is 1.8.9.2's:
// every bundled process but an app extension.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "../common/BundledPath.h"

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

static const char *const kUIParts[] = {
    "BrightnessKeyTweak", "GraveEscapeTweak", "MacAppBridge", "MacLargeTitles", "MixAudio", "TabMuteTweak", NULL
};

static int CountParts(const char *path, const char *bid, const char *ext) {
    int n = 0;
    for (int i = 0; kUIParts[i]; i++) {
        if (MSBDPartWantedInProcess(kUIParts[i], path, bid, ext)) n++;
    }
    return n;
}

int main(void) {
    // 1. Reynard's 5 background helper processes (including when Info.plist has no NSExtension or claims ui-services) and non-UI .appex bundles get 0 parts
    Check(CountParts("/var/containers/Bundle/Application/9/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper",
                     "com.minh-ton.Reynard.Helper", "") == 0
          && CountParts("/var/containers/Bundle/Application/9/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper",
                        "com.minh-ton.Reynard.Helper", "com.apple.ui-services") == 0,
          "Reynard Helper.appex gets 0 parts (eliminates all 5x5 = 25 helper dlopens)");
    Check(CountParts("/Applications/Weather.app/PlugIns/WeatherWidget.appex/WeatherWidget",
                     "com.apple.weather.widget", "com.apple.widgetkit-extension") == 0
          && CountParts("/System/Library/ExtensionKit/Extensions/CollectionsPoster.appex/CollectionsPoster",
                        "com.apple.CollectionsPoster", "com.apple.posterkit.provider") == 0
          && CountParts("/System/Library/Frameworks/QuickLookThumbnailing.framework/PlugIns/ThumbnailExtension.appex/ThumbnailExtension",
                        "com.apple.QuickLookThumbnailing.extension", "com.apple.quicklook.thumbnail") == 0
          && CountParts("/private/preboot/Cryptexes/OS/System/Library/ExtensionKit/Extensions/WebContentExtension.appex/com.apple.WebKit.WebContent",
                        "com.apple.WebKit.WebContent", "com.apple.web-browser-engine.webcontent") == 0,
          "widgets, posters, thumbnailers, and ExtensionKit WebContent .appex get 0 parts");

    // 2. Interactive UI .appex bundles keep UI parts (never MixAudio; 3rd-party skips MacLargeTitles)
    Check(CountParts("/Applications/MobileNotes.app/PlugIns/NotesShare.appex/NotesShare",
                     "com.apple.mobilenotes.SharingExtension", "com.apple.share-services") == 5,
          "Apple Share Sheet .appex keeps all 5 UI parts (no MixAudio)");
    Check(CountParts("/var/containers/Bundle/Application/5/KeyApp.app/PlugIns/Key.appex/Key",
                     "com.example.key.ext", "com.apple.keyboard-service") == 4,
          "3rd-party keyboard .appex keeps 4 UI parts (skips MixAudio and MacLargeTitles)");
    Check(CountParts("/var/containers/Bundle/Application/6/PassApp.app/PlugIns/AutoFill.appex/AutoFill",
                     "com.example.pass.autofill", "com.apple.authentication-services-credential-provider-ui") == 4,
          "credential-provider-ui .appex keeps 4 UI parts");
    Check(CountParts("/Applications/Custom.app/PlugIns/UnknownUI.appex/UnknownUI",
                     "com.apple.custom.unknown", "") == 5,
          ".appex with unreadable extension point fails open for UI parts");

    // 3. XPC services: no UI part; MixAudio as in 1.8.9.2 (WebKit's GPU, WebContent and Networking services, any framework helper)
    static const char *const kXPC[][2] = {
        { "/System/Library/Frameworks/WebKit.framework/XPCServices/com.apple.WebKit.GPU.xpc/com.apple.WebKit.GPU", "com.apple.WebKit.GPU" },
        { "/System/Library/Frameworks/WebKit.framework/XPCServices/com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent", "com.apple.WebKit.WebContent" },
        { "/System/Library/Frameworks/WebKit.framework/XPCServices/com.apple.WebKit.Networking.xpc/com.apple.WebKit.Networking", "com.apple.WebKit.Networking" },
        { "/System/Library/PrivateFrameworks/IMDPersistence.framework/XPCServices/IMDPersistenceAgent.xpc/IMDPersistenceAgent", "com.apple.imdpersistence.IMDPersistenceAgent" },
        { NULL, NULL }
    };
    int xpcOk = 1;
    for (int i = 0; kXPC[i][0]; i++) {
        if (CountParts(kXPC[i][0], kXPC[i][1], "") != 1 || !MSBDPartWantedInProcess("MixAudio", kXPC[i][0], kXPC[i][1], "")) { xpcOk = 0; printf("      (xpc: %s)\n", kXPC[i][1]); }
    }
    Check(xpcOk, "XPC services (WebKit GPU / WebContent / Networking, a framework helper) get MixAudio alone, as in 1.8.9.2 (1 part instead of 6)");

    // 4. PrivateFrameworks/*.app daemons and WidgetRenderer_Default.app: no UI part, MixAudio as in 1.8.9.2
    Check(CountParts("/System/Library/PrivateFrameworks/IMCore.framework/imagent.app/imagent", "com.apple.imagent", "") == 1
          && CountParts("/System/Library/PrivateFrameworks/SocialLayer.framework/sociallayerd.app/sociallayerd", "com.apple.sociallayerd", "") == 1
          && CountParts("/Applications/WidgetRenderer_Default.app/WidgetRenderer_Default", "com.apple.chrono.WidgetRenderer-Default", "") == 1
          && MSBDPartWantedInProcess("MixAudio", "/System/Library/PrivateFrameworks/IMCore.framework/imagent.app/imagent", "com.apple.imagent", ""),
          "imagent.app, sociallayerd.app and WidgetRenderer_Default.app get MixAudio alone, as in 1.8.9.2");

    // 5. MacLargeTitles + MixAudio per-app rules
    Check(CountParts("/System/Library/CoreServices/SpringBoard.app/SpringBoard", "com.apple.springboard", "") == 6
          && MSBDPartWantedInProcess("MixAudio", "/System/Library/CoreServices/SpringBoard.app/SpringBoard", "com.apple.springboard", "")
          && MSBDPartWantedInProcess("MacLargeTitles", "/System/Library/CoreServices/SpringBoard.app/SpringBoard", "com.apple.springboard", ""),
          "SpringBoard keeps MacLargeTitles (publishes its switch) and MixAudio (idle there by MAExcludedProcess, loaded as in 1.8.9.2)");
    Check(CountParts("/Applications/MobileNotes.app/MobileNotes", "com.apple.mobilenotes", "") == 5
          && !MSBDPartWantedInProcess("MacLargeTitles", "/Applications/MobileNotes.app/MobileNotes", "com.apple.mobilenotes", "")
          && MSBDPartWantedInProcess("MixAudio", "/Applications/MobileNotes.app/MobileNotes", "com.apple.mobilenotes", ""),
          "MobileNotes skips MacLargeTitles (exception in LargeTitles.x) and keeps MixAudio");
    Check(CountParts("/var/containers/Bundle/Application/1/Player.app/Player", "com.example.player", "") == 5
          && MSBDPartWantedInProcess("MixAudio", "/var/containers/Bundle/Application/1/Player.app/Player", "com.example.player", "")
          && !MSBDPartWantedInProcess("MacLargeTitles", "/var/containers/Bundle/Application/1/Player.app/Player", "com.example.player", ""),
          "A 3rd-party app gets MixAudio + 4 UI parts, skips MacLargeTitles");
    Check(CountParts("/Applications/Calculator.app/Calculator", "com.apple.calculator", "") == 6
          && MSBDPartWantedInProcess("MixAudio", "/Applications/Calculator.app/Calculator", "com.apple.calculator", "")
          && MSBDPartWantedInProcess("MacLargeTitles", "/Applications/Calculator.app/Calculator", "com.apple.calculator", ""),
          "An Apple app that links no audio framework (Calculator) gets MixAudio and MacLargeTitles: all 6 parts, as in 1.8.9.2");

    // 6. MixAudio goes exactly where 1.8.9.2 put it (the regression 1.8.9.3's device pass found: Apple apps that play sound, with their audio two
    //    or more links away, had lost it under a "links no audio" skip). The path forms of the processes that play sound on iPadOS 15-18: Apple's
    //    own apps in /Applications and /System, the apps iPadOS keeps in containers or a cryptex, the call apps (MixAudio idles there itself),
    //    SpringBoard, Apple's services, user-installed apps of every kind. Only an app extension never gets it.
    static const char *const kMix[][2] = {
        { "/Applications/Preferences.app/Preferences", "com.apple.Preferences" },                     // Settings: ringtone previews
        { "/Applications/MobileSafari.app/MobileSafari", "com.apple.mobilesafari" },                  // Safari (15-17)
        { "/Applications/MobileSMS.app/MobileSMS", "com.apple.MobileSMS" },                           // Messages
        { "/Applications/Camera.app/Camera", "com.apple.camera" },                                     // Camera
        { "/Applications/MobileSlideShow.app/MobileSlideShow", "com.apple.mobileslideshow" },          // Photos: videos
        { "/Applications/MusicRecognition.app/MusicRecognition", "com.apple.musicrecognition" },
        { "/Applications/Web.app/Web", "com.apple.webapp" },                                           // Home Screen web apps
        { "/Applications/PosterBoard.app/PosterBoard", "com.apple.PosterBoard" },
        { "/Applications/Spotlight.app/Spotlight", "com.apple.Spotlight" },
        { "/System/Library/CoreServices/AccessibilityUIServer.app/AccessibilityUIServer", "com.apple.AccessibilityUIServer" },
        { "/Applications/InCallService.app/InCallService", "com.apple.InCallService" },                // MixAudio idles there itself
        { "/private/var/containers/Bundle/Application/1/Phone.app/Phone", "com.apple.mobilephone" },
        { "/var/jb/Applications/X.app/X", "com.apple.facetime" },
        { "/private/var/containers/Bundle/Application/520342ED-0000-0000-0000-000000000000/MobileSafari.app/MobileSafari", "com.apple.mobilesafari" },  // 18.5
        { "/private/preboot/Cryptexes/App/System/Applications/MobileSafari.app/MobileSafari", "com.apple.mobilesafari" },
        { "/private/var/containers/Bundle/Application/0D22A847-0000-0000-0000-000000000000/Game.app/Game", "com.example.game" },   // App Store / TrollStore
        { "/var/containers/Bundle/Application/0D22A847-0000-0000-0000-000000000000/Game.app/Game", "com.example.game" },
        { "/private/preboot/0123ABCD/dopamine-AbCdEf/procursus/Applications/Tool.app/Tool", "com.example.tool" },               // a jailbreak app (rootless)
        { "/var/jb/Applications/FileManager.app/FileManager", "com.example.files" },
        { "/private/var/containers/Bundle/Application/.jbroot-0123456789ABCDEF/Applications/Emu.app/Emu", "com.example.emu" },   // roothide
        { "/System/Library/Frameworks/WebKit.framework/XPCServices/com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent", "com.apple.WebKit.WebContent" },
        { NULL, NULL }
    };
    int mixOk = 1;
    for (int i = 0; kMix[i][0]; i++) {
        if (!MSBDPartWantedInProcess("MixAudio", kMix[i][0], kMix[i][1], "")) { mixOk = 0; printf("      (no MixAudio: %s)\n", kMix[i][0]); }
        if (!MSBDPartWantedInProcess("MixAudio", kMix[i][0], "", "")) mixOk = 0;   // (bundle id unread: the same)
    }
    Check(mixOk, "MixAudio in every bundled process that is not an extension: Apple's own apps (also those that link no audio), the call apps, SpringBoard, services, user apps of every kind");
    Check(!MSBDPartWantedInProcess("MixAudio", "/Applications/MobileNotes.app/PlugIns/NotesShare.appex/NotesShare", "com.apple.mobilenotes.SharingExtension", "com.apple.share-services")
          && !MSBDPartWantedInProcess("MixAudio", "/var/containers/Bundle/Application/5/KeyApp.app/PlugIns/Key.appex/Key", "com.example.key.ext", "com.apple.keyboard-service")
          && !MSBDPartWantedInProcess("MixAudio", "/private/preboot/Cryptexes/OS/System/Library/ExtensionKit/Extensions/WebContentExtension.appex/com.apple.WebKit.WebContent", "com.apple.WebKit.WebContent", "com.apple.web-browser-engine.webcontent")
          && !MSBDPartWantedInProcess("MixAudio", "/private/preboot/Cryptexes/OS/System/Library/ExtensionKit/Extensions/NetworkingExtension.appex/com.apple.WebKit.Networking", "com.apple.WebKit.Networking", "com.apple.web-browser-engine.networking")
          && !MSBDPartWantedInProcess("MixAudio", "/usr/libexec/mediaserverd", "", "")
          && !MSBDPartWantedInProcess("MixAudio", "", "", "") && !MSBDPartWantedInProcess("MixAudio", NULL, NULL, NULL),
          "never in an ordinary app extension (widgets, keyboards, share sheets, WebContent/Networking), a bare daemon or a process without a path");
    Check(CountParts("/System/Library/ExtensionKit/Extensions/GPUExtension.appex/com.apple.WebKit.GPU", "com.apple.WebKit.GPU", "com.apple.web-browser-engine.gpu") == 1
          && CountParts("/private/preboot/Cryptexes/OS/System/Library/ExtensionKit/Extensions/GPUExtension.appex/com.apple.WebKit.GPU", "com.apple.WebKit.GPU", "") == 1
          && MSBDPartWantedInProcess("MixAudio", "/System/Library/ExtensionKit/Extensions/GPUExtension.appex/com.apple.WebKit.GPU", "com.apple.WebKit.GPU", "")
          && !MSBDPartWantedInProcess("MacAppBridge", "/System/Library/ExtensionKit/Extensions/GPUExtension.appex/com.apple.WebKit.GPU", "com.apple.WebKit.GPU", ""),
          "WebKit GPUExtension.appex (iPadOS 17-18 Safari web audio) gets MixAudio alone and zero UI parts");

    // 7. Web Apps (1.9.0, T1): each web app is its own copy of the Gecko app (id local.webapp.<16 hex>, webapps-build-plan.md WA0) with its own
    //    copy of PlugIns/Reynard Helper.appex/ (bundle id <id>.Helper). Its helpers (content, GPU, network, utility) get none of our parts on
    //    every path form (layout A in /var/jb/Applications, rootless's real path, a container), whatever their Info.plist claims; the web app
    //    itself is a third-party app like any other (4 UI parts + MixAudio, no MacLargeTitles).
    static const char *const kWebAppHelpers[] = {
        "/var/jb/Applications/local.webapp.0123456789abcdef.app/PlugIns/Reynard Helper.appex/Reynard Helper",
        "/private/preboot/0123ABCD/dopamine-AbCdEf/procursus/Applications/local.webapp.0123456789abcdef.app/PlugIns/Reynard Helper.appex/Reynard Helper",
        "/private/var/containers/Bundle/Application/0D22A847-0000-0000-0000-000000000000/local.webapp.0123456789abcdef.app/PlugIns/Reynard Helper.appex/Reynard Helper",
        NULL
    };
    int helpersOk = 1;
    for (int i = 0; kWebAppHelpers[i]; i++) {
        for (int k = 0; k < 3; k++) {
            const char *ext = k == 0 ? "" : k == 1 ? "com.apple.ui-services" : "com.apple.share-services";
            if (CountParts(kWebAppHelpers[i], "local.webapp.0123456789abcdef.Helper", ext) != 0 || CountParts(kWebAppHelpers[i], "", ext) != 0
                || MSBDPartWantedInProcess("MixAudio", kWebAppHelpers[i], "local.webapp.0123456789abcdef.Helper", ext)) { helpersOk = 0; printf("      (web app helper: %s, %s)\n", kWebAppHelpers[i], ext); }
        }
    }
    Check(helpersOk, "a web app's Gecko helpers (PlugIns/Reynard Helper.appex/, id <id>.Helper) get 0 parts on every path form, whatever extension point they claim");
    Check(CountParts("/var/jb/Applications/local.webapp.0123456789abcdef.app/Reynard", "local.webapp.0123456789abcdef", "") == 5
          && MSBDPartWantedInProcess("MixAudio", "/var/jb/Applications/local.webapp.0123456789abcdef.app/Reynard", "local.webapp.0123456789abcdef", "")
          && !MSBDPartWantedInProcess("MacLargeTitles", "/var/jb/Applications/local.webapp.0123456789abcdef.app/Reynard", "local.webapp.0123456789abcdef", ""),
          "the web app itself keeps 4 UI parts + MixAudio (a third-party app: no MacLargeTitles)");

    return fails ? 1 : 0;
}
