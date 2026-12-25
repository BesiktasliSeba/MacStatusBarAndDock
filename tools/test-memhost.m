// test-memhost.m: which app a helper process belongs to, asked once per process (statusbar/MSBDSystemUtilities.m DMMemHostPidForHelper and
// DMMemHostForgetGone, cut out by tools/test-memhost.sh), with a stand-in for iPadOS's process handles that counts the questions.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdio.h>
static int gAsked = 0; static int gLate = 0;   // (gLate: this pid has no host at the first question)
static NSMutableDictionary *gTimes;
@interface TRBSProcessIdentifier : NSObject
@property int pid;
@end
@implementation TRBSProcessIdentifier
+ (id)identifierWithPid:(int)p { TRBSProcessIdentifier *i = [self new]; i.pid = p; return i; }
@end
@interface TRBSProcessHandle : NSObject
@property int pid;
@property (strong) id hostProcess;
@end
@implementation TRBSProcessHandle
+ (id)handleForIdentifier:(TRBSProcessIdentifier *)i error:(NSError **)e {
    gAsked++;
    int n = [gTimes[@(i.pid)] intValue]; gTimes[@(i.pid)] = @(n + 1);
    TRBSProcessHandle *h = [self new]; h.pid = i.pid;
    if (i.pid % 10 != 0 && !(i.pid == gLate && n == 0)) { TRBSProcessHandle *o = [self new]; o.pid = 50; h.hostProcess = o; }   // (every tenth has none)
    return h;
}
@end
static id DMCall(id o, NSString *n) { SEL s = NSSelectorFromString(n); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
#include HOST_INC
static int bad = 0;
static void row(int ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) bad = 1; }
static int sweep(int first, int n) {
    int before = gAsked; NSMutableSet *asked = [NSMutableSet set];
    for (int p = first; p < first + n; p++) { DMMemHostPidForHelper(p); [asked addObject:@(p)]; }
    DMMemHostForgetGone(asked);
    return gAsked - before;
}
int main(void) {
    @autoreleasepool {
        gTimes = [NSMutableDictionary dictionary]; gLate = 1003;
        int a = sweep(1001, 200), b = sweep(1001, 200), c = sweep(1001, 200), d = sweep(1001, 200);
        row(a == 200, [NSString stringWithFormat:@"200 helpers, the first sweep: %d questions", a]);
        row(b == 21, [NSString stringWithFormat:@"  ... the second asks only the 21 without a host once more (%d)", b]);
        row(c == 0 && d == 0, [NSString stringWithFormat:@"  ... then none (%d and %d; about 200 at each sweep before)", c, d]);
        row(DMMemHostPidForHelper(1003) == 50, @"a helper that had no host yet at the first question has it from the second");
        row(DMMemHostPidForHelper(1010) == 0, @"one without a host stays without");
        sweep(1101, 100); row(gMemHostByPid.count == 100, @"helpers that are gone are forgotten");
        int e = sweep(1001, 200); row(e == 100, [NSString stringWithFormat:@"  ... and a number that comes back is asked anew (%d)", e]);
        sweep(2001, 3000); row(gMemHostByPid.count <= 1024, @"never more than 1024 kept");
        return bad;
    }
}
