// test-cmdqback.m -- Mac test: Command-Q quits again once a shortcut of one's own on it is gone (1.9.5.3.2, 1086). Built and run by tools/test-cmdqback.sh: the
// three functions of statusbar/MSBDInputRouter.x that say whose keys are whose (-DMKCYoursLoad, run when the shortcuts change, -DMKCYoursPublish and
// -DMQuitPublishCmdQYours) are cut out into cq-real.inc and run here with the real rules, on a stand-in of Darwin's states and notices: a post reaches the one who
// listens for it in SpringBoard, as DMQuitInstallCmdQShortcut sets it up. What an app does with Command-Q is common/QuitPurge.h's own question.
#import <Foundation/Foundation.h>
#include "KeyboardChords.h"
#include "QuitPurge.h"
static NSMutableDictionary<NSString *, NSNumber *> *gStates; static NSMutableArray<NSString *> *gNames; static int gPosts;
static void Heard(NSString *name);
#define NOTIFY_TOKEN_INVALID (-1)
#define NOTIFY_STATUS_OK 0
static uint32_t notify_register_check(const char *n, int *t) { [gNames addObject:@(n)]; *t = (int)gNames.count; return 0; }
static uint32_t notify_get_state(int t, uint64_t *s) { *s = gStates[gNames[t - 1]].unsignedLongLongValue; return 0; }
static uint32_t notify_set_state(int t, uint64_t s) { gStates[gNames[t - 1]] = @(s); return 0; }
static uint32_t notify_post(const char *n) { gPosts++; if (gPosts < 200) Heard(@(n)); return 0; }
#define notify_register_dispatch(name, t, q, b) ((void)(name), (void)(t), 0)
#ifndef kMSBDModTapUsedNote
#define kMSBDModTapUsedNote "x"
#endif
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)
static MSBDKCYoursSet gKCYours; static NSArray *gCSRules; static BOOL gCSSwitch = YES, gCSKeyPilot, gStockBar, gOff, gGuided, gQuitListens = YES; static NSArray *gKeyPilotRules;
static BOOL DMBeingSwitchedOff(void) { return gOff; }
static BOOL DMStockBarPending(void) { return NO; }
static BOOL MSBDGuidedAccessActive(void) { return gGuided; }
static NSArray *DMKCKeyPilotRules(void) { return gKeyPilotRules ?: @[]; }
static int gKeysAgain; static void DMMSWKeysRefresh(void) { gKeysAgain++; }
static void DMQuitPublishCmdQYours(void);
#include "cq-real.inc"
static void DMWindowKeysYoursChanged(void) { gKeysAgain++; }
static void Heard(NSString *name) { if ([name isEqualToString:@kMSBDKCYoursState]) DMQuitPublishCmdQYours(); }

static int fails; static void ok(BOOL c, const char *w) { printf("%s  %s\n", c ? "PASS" : "FAIL", w); if (!c) fails++; }
static NSDictionary *Rule(long key, NSString *letter, unsigned long long mods) { return @{@"keyCode": @(key), @"key": letter, @"modifiers": @(mods), @"action": @"app:com.apple.calculator", @"enabled": @YES}; }
static BOOL Quits(void) { return MSBDQuitAppBridgeMayForwardCmdQ(gStates[@kMSBDQuitYoursState].unsignedLongLongValue); }   // (an app hands Command-Q to us, and it is quit)
static void Changed(NSArray *rules) { gCSRules = rules; DMKCYoursLoad(); }   // (Settings saved the shortcuts: DMCSLoad ends with it)
static void Recorded(void) { DMQuitPublishCmdQYours(); }                     // (a recording in Settings has ended: its own notice)
int main(void) { @autoreleasepool {
    gStates = [NSMutableDictionary dictionary]; gNames = [NSMutableArray array];
    NSDictionary *q = Rule(kMSBDQuitHIDQ, @"q", kMSBDModCommand), *other = Rule(0x04, @"a", kMSBDModCommand | kMSBDModControl), *shiftF = Rule(0x2E, @"=", kMSBDModShift | kMSBDModCommand);
    gCSRules = @[]; DMKCYoursLoad(); DMQuitPublishCmdQYours();
    ok(Quits(), "no shortcut of one's own: Command-Q quits the app");
    Changed(@[q]); Recorded(); ok(!Quits(), "a shortcut of one's own on Command-Q: the key is that shortcut's");
    Changed(@[]); ok(Quits(), "deleted: Command-Q quits again at once");
    Changed(@[other]); Recorded(); Changed(@[other, q]); ok(!Quits(), "one put on it without a recording (an import): the key is the shortcut's at once");
    Changed(@[other]); ok(Quits(), "deleted with another shortcut left: Command-Q quits again");
    Changed(@[other, q]); Recorded(); gCSSwitch = NO; DMKCYoursLoad(); ok(Quits(), "Custom Shortcuts switched off: Command-Q quits again");
    gCSSwitch = YES; DMKCYoursLoad(); ok(!Quits(), "  ... and on: the shortcut's again");
    Changed(@[other, q, shiftF]); ok(!Quits(), "another shortcut added: Command-Q stays the first one's"); Changed(@[]); ok(Quits(), "all deleted: Command-Q quits");
    gCSKeyPilot = YES; gKeyPilotRules = @[q]; DMKCYoursLoad(); ok(!Quits(), "KeyPilot's rule on Command-Q: KeyPilot's"); gKeyPilotRules = @[]; DMKCYoursLoad(); ok(Quits(), "  ... deleted there: Command-Q quits"); gCSKeyPilot = NO;
    int was = gPosts; for (int i = 0; i < 5; i++) DMKCYoursLoad(); ok(gPosts == was, "the same shortcuts read again: nobody is told anything");
    gStockBar = YES; DMKCYoursLoad(); ok(!Quits() && !gStates[@kMSBDQuitYoursState].unsignedLongLongValue, "Use Stock Status Bar: the word stays empty, Command-Q is the apps' own"); gStockBar = NO;
    gOff = YES; DMKCYoursLoad(); ok(!gStates[@kMSBDQuitYoursState].unsignedLongLongValue, "switched off: the same"); gOff = NO;
    gGuided = YES; DMKCYoursLoad(); ok(!gStates[@kMSBDQuitYoursState].unsignedLongLongValue, "in Guided Access: the same"); gGuided = NO; DMKCYoursLoad(); ok(Quits(), "  ... and after it Command-Q quits");
    gStates = [NSMutableDictionary dictionary]; gQuitListens = NO; Changed(@[]); Recorded();
    ok(!gStates[@kMSBDQuitYoursState].unsignedLongLongValue, "nobody in SpringBoard quits on it (that piece left out after a crash): Command-Q is the apps' own, not dead");
    gQuitListens = YES; DMQuitPublishCmdQYours(); ok(Quits(), "  ... and somebody does: it quits");
    printf("%d failed\n", fails); return fails ? 1 : 0;
} }
