// test-dockrecord.m: common/DockRecord.h on stand-in classes whose method has the types SpringBoard's has (from tools/hooktypes-ipados.txt, given
// as arguments: "<version> <types>"), and DMDockMetrics as dock/Dock.x declares it (record.h, cut out by test-dockrecord.sh).
#import <Foundation/Foundation.h>
typedef struct UIEdgeInsets { double top, left, bottom, right; } UIEdgeInsets;   // (UIKit's, with its name: the name is in the type)
#include "record.h"
#include "DockRecord.h"
static int bad = 0;
static void check(BOOL ok, NSString *what) { printf("%s %s\n", ok ? "ok   " : "FAIL:", what.UTF8String); if (!ok) bad++; }
static Class withTypes(const char *types) {
    static int n = 0;
    Class c = objc_allocateClassPair([NSObject class], [NSString stringWithFormat:@"DockStandIn%d", n++].UTF8String, 0);
    if (types) class_addMethod(c, sel_registerName("getMetrics:forBounds:"), (IMP)abort, types);
    objc_registerClassPair(c);
    return c;
}
int main(int argc, char **argv) {
    @autoreleasepool {
        const char *ours = @encode(DMDockMetrics *);
        check(sizeof(DMDockMetrics) == 26 * sizeof(double), @"our record is 26 numbers");
        for (int i = 1; i < argc; i++) {
            char *sp = strchr(argv[i], ' ');
            if (!sp) { check(NO, @"an argument without types"); continue; }
            check(MSBDDockRecordKnown(withTypes(sp + 1), ours), [NSString stringWithFormat:@"iPadOS %.*s: SpringBoard's record is ours", (int)(sp - argv[i]), argv[i]]);
        }
        #define R "{CGRect={CGPoint=dd}{CGSize=dd}}"
        #define I "{UIEdgeInsets=dddd}"
        check(!MSBDDockRecordKnown(withTypes("v56@0:8^{?=" R I R R I R R R R R "dd}16" R "24"), ours), @"iPadOS 26.0.1: a longer record: refused");
        check(!MSBDDockRecordKnown(withTypes("v56@0:8^{?=" R I R R R R "ddd}16" R "24"), ours), @"one number more at the end: refused");
        check(!MSBDDockRecordKnown(withTypes("v56@0:8^{?=" R R I R R R "dd}16" R "24"), ours), @"the same size in another order: refused");
        check(!MSBDDockRecordKnown(withTypes("v56@0:8@16" R "24"), ours), @"an object in place of the record: refused");
        check(!MSBDDockRecordKnown(withTypes("v24@0:8^{?=" R I R R R R "dd}16"), ours), @"no bounds asked for any more: refused");
        check(!MSBDDockRecordKnown(withTypes(NULL), ours), @"no such method: refused");
        check(!MSBDDockRecordKnown(Nil, ours), @"no such class: refused");
        Class sub = objc_allocateClassPair(withTypes("v56@0:8^{?=" R I R R R R "dd}16" R "24"), "DockStandInSub", 0);
        objc_registerClassPair(sub);
        check(MSBDDockRecordKnown(sub, ours), @"the method inherited: known");
    }
    printf("dockrecord: %s\n", bad ? "FAILED" : "all passed");
    return bad ? 1 : 0;
}
