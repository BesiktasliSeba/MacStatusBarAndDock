// test-mswreload.m -- the Mac Switcher switched off and on again at once (645), for test-mswreload.sh: the real saver and reader of the desktops
// (statusbar/MSBDMacSwitcher.m), the disk made slow.
#import <Foundation/Foundation.h>
#include "../common/StateWriter.h"
static int fails; static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface DMMSWModel : NSObject { @public NSMutableArray<NSNumber *> *desks; NSInteger cur; } @end @implementation DMMSWModel @end
static DMMSWModel *gMSWMain, *gMSWModel; static NSMutableDictionary<NSString *, DMMSWModel *> *gMSWModels; static NSMutableDictionary *gMSWWinDesk, *gMSWWinFrame, *gMSWFullScreen, *gMSWLeftSize, *gMSWFit, *gMSWAsideDesk, *gMSWAsideFrame, *gMSWShots; static NSMutableArray *gMSWAwayNatives;
static BOOL gMSWDesksDirty, gMSWKeysCopied; static NSInteger gMSWNextDesk = 5; static const NSInteger kMSWMaxDesks = 16;
#define gMSWDesks (gMSWModel->desks)
#define gMSWCur (gMSWModel->cur)
static DMMSWModel *DMMSWM(void) { if (!gMSWMain) { gMSWMain = [DMMSWModel new]; gMSWMain->desks = [@[@1] mutableCopy]; } if (!gMSWModel) gMSWModel = gMSWMain; return gMSWModel; }
static NSInteger MSWDispCurId(DMMSWModel *m) { return m->cur; }
static void MSWDispWrite(NSMutableDictionary *st, NSDictionary *m, NSInteger n) {}
static void MSWDispRead(NSDictionary *st, NSInteger max, DMMSWModel *m, NSMutableDictionary *ms, NSInteger *n) { m->desks = [([st[@"desktops"] isKindOfClass:[NSArray class]] ? st[@"desktops"] : @[@1]) mutableCopy]; }
static BOOL MSWDispDeskKnown(id d, DMMSWModel *m, id ms) { return [m->desks containsObject:d]; }
static void MSWAsideRead(id st, id a, id b) {}
static NSString *DMMSWDeskName(NSInteger i) { return @"x"; }
static void DMLog(NSString *s) {}
static NSString *gPath; static NSString *DMMSWStatePath(void) { return gPath; }
static int gLate;   // (ms the disk takes)
@interface NSDictionary (Slow) - (BOOL)slowWriteToFile:(NSString *)p atomically:(BOOL)a; @end
@implementation NSDictionary (Slow) - (BOOL)slowWriteToFile:(NSString *)p atomically:(BOOL)a { usleep(gLate * 1000); return [self writeToFile:p atomically:a]; } @end
#include "mr-real.inc"
static NSString *Desks(void) { return [gMSWMain->desks componentsJoinedByString:@","]; }
int main(int argc, const char **argv) { @autoreleasepool {
    if (argc < 2) return 2;
    gPath = @(argv[1]); [@{@"desktops": @[@1], @"windows": @{}} writeToFile:gPath atomically:YES];
    DMMSWLoad(); Check([Desks() isEqual:@"1"], @"the desktops of the last start are read");
    gLate = 150; gMSWMain->desks = [@[@1, @2, @3] mutableCopy]; gMSWWinDesk[@"app"] = @3;
    CFAbsoluteTime t = CFAbsoluteTimeGetCurrent(); DMMSWSave(); Check(CFAbsoluteTimeGetCurrent() - t < 0.1, @"two desktops more: saved without holding the main thread, as before");
    DMMSWLoad(); Check([Desks() isEqual:@"1,2,3"] && [gMSWWinDesk[@"app"] isEqual:@3], [NSString stringWithFormat:@"switched off and on again before the file was written: all three are there, the window on its own (%@)", Desks()]);
    gLate = 0; DMMSWSave(); DMMSWLoad(); Check([Desks() isEqual:@"1,2,3"], @"  ... and still at the next time");
    printf(fails ? "test-mswreload: %d FAILED\n" : "test-mswreload: all rows pass\n", fails); return fails ? 1 : 0;
} }
