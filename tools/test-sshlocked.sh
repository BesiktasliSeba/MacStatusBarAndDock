#!/bin/bash
# test-sshlocked.sh: our SSH control in Control Center on a locked iPad (1.9.5.3). Control Center opens over the Lock Screen: SSH could be switched there, and the
# address and the login line were shown. The real buttonTapped, what it does then, refresh and the question for the lock (ccmodule/MSBDSSHModule.m) with
# common/SSHSwitch.h's rule, on stand-ins of SpringBoard and the control. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=$(cd "${TREE:-..}" && pwd); W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "SSHSwitch.h"
static int gAsked = -1, gAskedTimes; static MSBDSSHState gState = { 1, -1, 0, 1 };
#define MSBDSSHAsk(on) (gAsked = (on), gAskedTimes++)
#define MSBDSSHReadState() gState
#define MSBDSSHInstalled() 1
#define MSBDEjectHelperRunning() 1
#define MSBDSSHAddress(b, n) snprintf(b, n, "198.51.100.7")
#define MSBDSSHLog(...) do {} while (0)
#define dispatch_after(...) do {} while (0)
static double gClock = 1000;
#define clock_gettime_nsec_np(c) ((uint64_t)(gClock * 1e9))
static int gLock; static BOOL gTells = YES;   // (what SpringBoard says; gTells NO: it has no such answer on this build)
@interface SBLockScreenManager : NSObject @end
@implementation SBLockScreenManager + (instancetype)sharedInstance { static id s; if (!s) s = [self new]; return s; } - (BOOL)isUILocked { return gLock; }
- (BOOL)respondsToSelector:(SEL)s { return s == @selector(isUILocked) ? gTells : [super respondsToSelector:s]; } @end
@interface Context : NSObject @property (copy) void (^answer)(BOOL); @property int times; @end
@implementation Context - (void)requestAuthenticationWithCompletionHandler:(void (^)(BOOL))a { self.answer = a; self.times++; } @end
@interface Label : NSObject @property (copy) NSString *text; @end @implementation Label @end
@interface Info : NSObject @property Label *reasonLine, *addressLine, *commandLine; @property CGRect frame; - (void)setNeedsLayout; @end
@implementation Info - (void)setNeedsLayout {} - (instancetype)init { if ((self = [super init])) { _reasonLine = [Label new]; _addressLine = [Label new]; _commandLine = [Label new]; } return self; } @end
@interface UIView : NSObject @property (copy) NSString *accessibilityLabel, *accessibilityValue; @end @implementation UIView @end
@class UIEvent;
@interface Control : NSObject { @public Info *_info; BOOL _pending; int _want; MSBDSSHState _before; unsigned _request, _tap; NSString *_reason; CFAbsoluteTime _reasonAt; id _ctx; NSString *failedWith; }
- (void)buttonTapped:(id)sender forEvent:(UIEvent *)event; - (void)refresh; - (void)askHelperFor:(int)want; - (void)failed:(const char *)why want:(int)want; @end
static const CGFloat kSSHInfoHeight = 58.0, kSSHInfoReasonHeight = 38.0;
#include "lock.inc"
@implementation Control
- (BOOL)isViewLoaded { return YES; } - (void)setSelected:(BOOL)s {} - (void)setSubtitle:(NSString *)s {} - (UIView *)buttonView { return nil; } - (id)contentModuleContext { return _ctx; }
- (void)failed:(const char *)why want:(int)want { failedWith = @(why); }
#include "control.inc"
@end
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static Control *fresh(int lock, BOOL tells) { gLock = lock; gTells = tells; gAsked = -1; gAskedTimes = 0; Control *c = [Control new]; c->_info = [Info new]; c->_ctx = [Context new]; [c refresh]; return c; }
static void turn(void) { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.05, false); }
static BOOL noAddress(Control *c) { return ![c->_info.addressLine.text containsString:@"198"] && !c->_info.commandLine.text.length; }
int main(void) { @autoreleasepool {
    Control *c = fresh(0, YES); ok("unlocked: the address and the login line are there", [c->_info.addressLine.text containsString:@"198.51.100.7"] && [c->_info.commandLine.text isEqualToString:@"ssh mobile@198.51.100.7"]);
    [c buttonTapped:nil forEvent:nil]; ok("... a tap switches at once, without a question", gAsked == 0 && gAskedTimes == 1 && [c->_ctx times] == 0);
    c = fresh(1, YES); ok("locked: neither", noAddress(c)); [c buttonTapped:nil forEvent:nil]; turn(); ok("... a tap asks for the unlock, SSH stays as it is", gAskedTimes == 0 && [c->_ctx times] == 1);
    Context *x = c->_ctx; if (x.answer) x.answer(NO); turn(); ok("... closed without the code: it still does", gAskedTimes == 0 && !c->failedWith);
    gLock = 0; dispatch_async(dispatch_get_global_queue(0, 0), ^{ if (x.answer) x.answer(YES); }); [NSThread sleepForTimeInterval:0.1]; turn(); ok("... unlocked, told on another thread: switched as asked, once, and the address shows", gAsked == 0 && gAskedTimes == 1 && [c->_info.addressLine.text containsString:@"198"]);
    c = fresh(1, YES); [c buttonTapped:nil forEvent:nil]; void (^late)(BOOL) = [c->_ctx answer]; gLock = 0; gClock += 61; if (late) late(YES); turn(); ok("... a yes more than a minute later: nothing is switched", late && gAskedTimes == 0);
    c = fresh(1, YES); [c buttonTapped:nil forEvent:nil]; void (^first)(BOOL) = [c->_ctx answer]; [c buttonTapped:nil forEvent:nil]; void (^second)(BOOL) = [c->_ctx answer]; if (first) first(YES); turn(); BOOL none = gAskedTimes == 0; gClock += 20; if (second) second(YES); turn(); ok("... tapped twice: only the newest tap's answer counts, once", none && gAskedTimes == 1 && gAsked == 0);
    c = fresh(0, YES); gLock = 1; [c refresh]; ok("locked again while it was there: the address goes with the next look", noAddress(c));
    c = fresh(0, NO); [c buttonTapped:nil forEvent:nil]; turn(); ok("SpringBoard does not say: as locked", noAddress(c) && gAskedTimes == 0 && [c->_ctx times] == 1);
    c = fresh(1, YES); c->_ctx = [NSObject new]; [c buttonTapped:nil forEvent:nil]; turn(); ok("no such question on this iPadOS: nothing is switched, and the reason is told", gAskedTimes == 0 && [c->failedWith isEqualToString:@"This iPad is locked."]);
    return bad; } }
EOM
go() { mkdir "$1"; local M="$2/ccmodule/MSBDSSHModule.m"; cp "$2/common/SSHSwitch.h" "$2/common/Asked.h" "$1/"
  awk '/^static int MSBDSSHLockedNow\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$M" > "$1/lock.inc"; awk '/^- \(BOOL\)showsOn \{/ || /^- \(void\)refresh \{/ || /^- \(void\)buttonTapped:.*\{$/ || /^- \(void\)askHelperFor:/ || /^- \(void\)unlockedForTap:/ {f=1} f {print} f && /^}/ {f=0}' "$M" > "$1/control.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-incomplete-implementation -Wno-objc-method-access -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$R" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/tree$n"; mkdir -p "$d/common" "$d/ccmodule"; cp "$R/common/SSHSwitch.h" "$R/common/Asked.h" "$d/common/"; cp "$R/ccmodule/MSBDSSHModule.m" "$d/ccmodule/"
  perl -0pi -e "$3" "$d/$2"; cmp -s "$R/$2" "$d/$2" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$W/m$n" "$d" > "$W/m$n.out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$W/m$n.out" | cut -c7-80))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$W/m$n.out"; bad=1; }; }
if [ -z "$TREE" ] && [ $bad = 0 ]; then
mtf "a tap does not ask for the lock (up to 1.9.5.2)" ccmodule/MSBDSSHModule.m 's/if \(MSBDSSHMayUse\(MSBDSSHLockedNow\(\)\)\) \{ \[self askHelperFor:want\]; return; \}/{ [self askHelperFor:want]; return; }/'
mtf "the address shows on a locked iPad (up to 1.9.5.2)" ccmodule/MSBDSSHModule.m 's/BOOL open = MSBDSSHMayUse\(MSBDSSHLockedNow\(\)\);/BOOL open = YES;/'
mtf "no answer counts as unlocked" common/SSHSwitch.h 's/return locked == 0;/return locked != 1;/'
mtf "a yes counts whenever it comes" ccmodule/MSBDSSHModule.m 's/ \|\| clock_gettime_nsec_np\(CLOCK_MONOTONIC_RAW\) - at > 60ull \* NSEC_PER_SEC\) \{/) {/'
mtf "an older tap's answer counts too" ccmodule/MSBDSSHModule.m 's/if \(tap != _tap \|\| /if (/'
mtf "closed without the code counts as unlocked" ccmodule/MSBDSSHModule.m 's/if \(unlocked\) dispatch_async/dispatch_async/'
fi
[ $bad = 0 ] && echo "PASS  test-sshlocked" || echo "FAIL  test-sshlocked"; exit $bad
