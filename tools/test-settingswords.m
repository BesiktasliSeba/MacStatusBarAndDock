// test-settingswords.m -- Mac test of Pair 2b of 556 (before any translation): what Settings, the crash guard and root's helpers keep in files is
// known again by ids, numbers and fixed English words, never by a shown text. Every file here is as 1.9.4 wrote it, and reads to the same words.
// -DSHOWN_CHANGED: built with a shown word changed (tools/test-settingswords.sh): the files and the report stay English, the pages change.
#import "../common/CrashExplain.h"
#import "../common/WebEngine.h"
#import "../common/WebAppRecord.h"
#import "../common/MemoryMonitorModel.h"
#import "../common/StorageItems.h"
#import "../common/TweakIndex.h"
#include "../common/SleepGuard.h"
#include "../common/OwnPageRows.h"
static int passes, fails;
static void eq(id got, id want, NSString *what) {
    BOOL ok = got == want || [got isEqual:want]; ok ? passes++ : fails++;
    if (!ok) printf("FAIL  %s\n      got:  %s\n      want: %s\n", what.UTF8String, [got description].UTF8String, [want description].UTF8String);
}
static void yes(BOOL ok, NSString *what) { eq(@(ok), @YES, what); }
static NSDictionary *Record(int action, NSString *lines) {
    [[NSString stringWithFormat:@"time %ld\naction %d\ntested 1\nios 16.5\nbuild 1.9.4\nverdict 1\nblamed MacStatusBarCore.dylib_(faulting_thread)\n%@", (long)time(NULL), action, lines]
        writeToFile:@MSBD_GUARD_RECORD atomically:YES encoding:NSUTF8StringEncoding error:nil];
    return MSBDCrashRecord();
}
int main(void) {
    @autoreleasepool {
    // ---- the guard's record: a switch by domain and key, a part by its library; the words beside them ----
    NSDictionary *r = Record(1, @"switch com.besiktasliseba.macstatusbar macBanners Mac-Style Banners\nswitch com.besiktasliseba.dockmagnification magnify Dock Magnification\n");
    NSString *s = MSBDGuardExplanation(1, NO, NO);
#ifdef SHOWN_CHANGED
    eq(s, @"SpringBoard crashed twice after “横幅” and “Dock Magnification” were turned on, so they were turned off. If this keeps happening, tap Report a Problem.", @"the footer has the switch's word of today, found by its key");
#else
    eq(s, @"SpringBoard crashed twice after “Mac-Style Banners” and “Dock Magnification” were turned on, so they were turned off. If this keeps happening, tap Report a Problem.", @"two switches, as 1.9.4 said it");
#endif
    eq(MSBDGuardActionWords(r), @"turned off “Mac-Style Banners” and “Dock Magnification”", @"Report a Problem: the record's own English words");
    r = Record(4, @"feature com.besiktasliseba.macstatusbar macBanners 0 Mac-Style Banners|the Mac-style banners\npart DockMagnification the Dock|the Dock\nagain\n");
#ifdef SHOWN_CHANGED
    eq(MSBDStepSentence(r), @"SpringBoard crashed again in the Mac-style banners and the Dock, so “横幅” was turned off and the Dock was turned off for now.", @"a part that crashed: its word of today");
#else
    eq(MSBDStepSentence(r), @"SpringBoard crashed again in the Mac-style banners and the Dock, so “Mac-Style Banners” was turned off and the Dock was turned off for now.", @"a part and a switch, as 1.9.4 said it");
#endif
    eq(MSBDGuardActionWords(r), @"turned off “Mac-Style Banners”, stopped loading the Dock (DockMagnification) (only what crashed)", @"... the report as before");
    r = Record(1, @"switch com.besiktasliseba.macstatusbar menuBarSize Menu Bar Size\nswitch com.besiktasliseba.macstatusbar wifiMenu Wi-Fi Menu\n");
    eq(MSBDGuardExplanation(1, NO, NO), @"SpringBoard crashed twice after “Wi-Fi Menu” was turned on and a larger Menu Bar Size was picked, so “Wi-Fi Menu” was turned off and Menu Bar Size was set back to Small. If this keeps happening, tap Report a Problem.", @"one switch and the size");
    eq(MSBDAndList(@[]), @"", @"no names"); eq(MSBDAndList(@[@"a"]), @"a", @"one name"); eq(MSBDAndList(@[@"a", @"b", @"c"]), @"a, b and c", @"three names");
    // ---- a cause that names its library: known by the same words, in files of 1.9.4 too ----
    eq(MSBDCauseWithLibrary(@"X: -[Other y]: unrecognized selector", @"Other.dylib"), @"X: -[Other y]: unrecognized selector (that class is in Other.dylib)", @"the library added as 1.9.4 added it");
    yes(MSBDGuardClassAsked("X: -[Other y]: unrecognized selector\t") && !MSBDGuardClassAsked("X: -[Other y]: unrecognized selector (that class is in Other.dylib)\t"), @"a stored cause with its library is not asked again");
    eq(MSBDWithoutStop(@"Out of memory.."), @"Out of memory", @"English: every dot at the end goes, as before"); eq(MSBDWithoutStop(@"内存不足。"), @"内存不足", @"a Chinese full stop goes");
    eq(MSBDWithoutStop(@"cut…"), @"cut…", @"three dots stay"); eq(MSBDWithoutStop(@""), @"", @"nothing"); eq(MSBDWithoutStop(nil), nil, @"no cause");
    // ---- Why Did an App Reload?: the history file ----
    NSDictionary *words = @{ @1: @"Closed for low memory", @2: @"Exceeded background memory budget", @3: @"System file cache limit reached", @4: @"System low on memory", @5: @"System memory pressure",
        @6: @"System memory pressure", @7: @"Exceeded app memory limit", @8: @"Low storage memory pressure", @10: @"System kernel memory full", @11: @"System memory pressure", @12: @"System low on memory", @13: @"System low on memory" };
    for (NSNumber *c in words) eq(MSBDJetsamShownReason(@{ @"code": c, @"reason": words[c] }), words[c], [NSString stringWithFormat:@"code %@ of 1.9.4: the same words", c]);
    eq(MSBDJetsamShownReason(@{ @"code": @7, @"reason": @"超出内存限制" }), @"Exceeded app memory limit", @"written in another language: today's words, by its code");
    eq(MSBDJetsamShownReason(@{ @"reason": @"Exceeded app memory limit" }), @"Exceeded app memory limit", @"an entry without a code: its words"); eq(MSBDJetsamShownReason(@{ @"code": @9 }), @"Low memory", @"neither: Low memory, as before");
    eq(MSBDJetsamShownReason(@{ @"code": @"7", @"reason": @5 }), @"Low memory", @"not as we write it: no crash");
    NSArray *h = MSBDJetsamAppendHistory(@[], @"a.b", @"App", 1, 7, NO, YES, 0, 1000.0);
    eq(h.firstObject, (@{ @"bundleID": @"a.b", @"appName": @"App", @"reason": @"Exceeded app memory limit", @"code": @7, @"timestamp": @1000.0 }), @"what is written: as 1.9.4 writes it");
    // ---- the web engine's state file ----
    NSString *miss = @"The web engine is missing. Tap Download Again to get the web engine.";
    NSMutableDictionary *old = [MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, miss) mutableCopy];
    NSSet *keys = [NSSet setWithArray:old.allKeys]; NSSet *was = [NSSet setWithArray:@[@"phase", @"tag", @"source", @"bytes", @"total", @"error", @"at", @"pid"]];
    eq(old[@"error"], miss, @"the file's sentence is the English one"); yes([keys isEqual:was] && MSBDWebEngineStateFrom(old), @"the file has the same eight keys as 1.9.4's and is read");
#ifdef SHOWN_CHANGED
    eq(MSBDWebEngineStateLine(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, @"No room."), NULL), @"没有空间。", @"a helper's sentence is the key of what is shown");
#else
    eq(MSBDWebEngineStateLine(MSBDWebEngineStateMake(MSBDWebEngineFailed, @"", 0, 0, miss), NULL), miss, @"the row's sentence as before");
#endif
    // ---- the other files of root's helpers ----
    NSString *off = @"MacStatusBar is switched off in iCleaner Pro. Your window engine's own settings are back. Respring to finish.";
    eq([NSString stringWithFormat:kMSBDOffAlertFormat, @"iCleaner Pro"], off, @"MacStatusBar Is Off: the file as 1.9.4 writes it"); eq(MSBDMadeValue(kMSBDOffAlertFormat, off), @"iCleaner Pro", @"... the tool read back");
    eq(MSBDShownOffAlert(off), off, @"... shown as before"); eq(MSBDShownOffAlert(@"Something else."), @"Something else.", @"another sentence: as it stands"); eq(MSBDMadeValue(kMSBDOffAlertFormat, nil), nil, @"no file, no tool");
    eq(MSBDMadeValue(@MSBD_SI_JAILBREAK_INFO, @"Files of Dopamine and its command-line tools"), @"Dopamine", @"iPad Storage: the jailbreak's name from 1.9.4's line");
    eq(MSBDMadeValue(@MSBD_SI_APPDATA_INFO, @"Data of Tweaks kept outside the app"), @"Tweaks", @"... an app's"); eq(MSBDMadeValue(@MSBD_SI_MACOS_INFO, @"macOS system files used to run Mac apps"), nil, @"... no version, no value");
    yes(MSBDSIOwnName(kMSBDSITweaks) && MSBDSIOwnName(kMSBDSIJailbreak) && MSBDSIOwnName(kMSBDSIPackages) && MSBDSIOwnName(kMSBDSIMacOS) && MSBDSIOwnName(kMSBDSIWebEngine), @"iPad Storage: these names are our words");
    yes(!MSBDSIOwnName(kMSBDSIAppFolder) && !MSBDSIOwnName(kMSBDSINamed) && !MSBDSIOwnName(kMSBDSIWebApp), @"... an app's, a web app's and a folder's are their own");
    { const char *why = NULL; double again = 0; time_t now = 100000; MSBDSGDecide(now - 600, now, 1, 0, 0, 0, 0, 0, &why, &again); eq(@(why), @"Sleep Guard is off", @"Sleep Guard's state file: the word of 1.9.4"); eq(@(why), @MSBD_SG_WHY_OFF, @"... known by one constant"); }
    eq(MSBDWebAppAliasName(@"..."), @"Web App.app", @"an alias of a web app without a usable name: its file name as before");
    // ---- the pages' footers from the plists ----
    eq(MSBDFinderFooterWithInstallAnyway(@"A.", @"B."), @"A.\n\nB.", @"Finder's footer: the paragraph added"); eq(MSBDFinderFooterWithInstallAnyway(@"A.", nil), @"A.", @"... no text, nothing added");
    // ---- Settings' search ----
    NSArray *(^find)(NSString *, NSString *) = ^NSArray *(NSString *title, NSString *typed) { MTIEntry *e = [MTIEntry new]; e.title = title; e.tokens = MTITokens(title, nil); return MTIMatch(@[e], typed, 0); };
    yes(find(@"Hide the Dock", @"dock").count == 1 && find(@"Hide the Dock", @"hid do").count == 1 && find(@"Hide the Dock", @"ock").count == 0 && find(@"Hide the Dock", @"dock x").count == 0, @"English: a word from its beginning, as before");
    yes(find(@"隐藏程序坞", @"隐藏").count == 1 && find(@"隐藏程序坞", @"程序坞").count == 1 && find(@"隐藏程序坞", @"桌面").count == 0, @"Chinese: anywhere in the title");
    yes(find(@"ซ่อน Dock", @"dock").count == 1 && find(@"Dock’u Gizle", @"gizle").count == 1 && find(@"Dock’u Gizle", @"izle").count == 0, @"Thai with an English word; Turkish as English");
    }
    printf("test-settingswords rules: %d pass, %d fail\n", passes, fails);
    return fails ? 1 : 0;
}
