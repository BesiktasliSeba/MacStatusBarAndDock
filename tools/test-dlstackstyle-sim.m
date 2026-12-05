// test-dlstackstyle-sim.m -- smoothness of the tweak's Downloads stack (Stack Style's companion): the real -fillList: (rows used again, DMDLRowPoolKey) and the
// real -searchTyped (a pause before the list follows the typing) cut out of dock/Downloads.m by test-dlstackstyle.sh, run in Mac Catalyst's UIKit on
// stand-ins of the row and the panel. Counts rows made and listings run; no device, no files.
#import <UIKit/UIKit.h>
#include "DownloadsStackStyle.h"

static int fails, checks;
#define CK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL  "); printf(__VA_ARGS__); printf("\n"); } } while (0)

#include "ds-model.inc"          // (the model: DMDownload / DMDownloadSource, as Downloads.m has them)
#include "ds-rowtop.inc"         // (DMDownloadRowTop)

static unsigned long gRowsInit;
@interface DMDownloadRow : UIControl
@property (nonatomic, strong) DMDownload *download;
@property (nonatomic, copy) NSString *poolKey;
- (instancetype)initWithDownload:(DMDownload *)d width:(CGFloat)width;
@end
@implementation DMDownloadRow
- (instancetype)initWithDownload:(DMDownload *)d width:(CGFloat)width {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, width, 56)])) return nil;
    self.download = d; gRowsInit++;
    return self;
}
@end
#include "ds-poolkey.inc"        // (DMDLRowPoolKey)

static unsigned long gListings;
@interface DMDownloadsPanel : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIScrollView *list;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMDownloadRow *> *rowPool;
@property (nonatomic) unsigned long rowsMade, searchEdits;
@property (nonatomic) BOOL searchPending;
@end
@implementation DMDownloadsPanel
- (void)rowTapped:(DMDownloadRow *)row event:(UIEvent *)event {}
- (void)rowPress:(UILongPressGestureRecognizer *)g {}
- (void)pinListToBottom {}
- (void)searchChanged { self.searchPending = NO; gListings++; }
#include "ds-fill.inc"           // (-fillList:)
#include "ds-typed.inc"          // (-searchTyped)
@end

static DMDownload *Item(NSString *name, double when, long long size) {
    DMDownload *d = [DMDownload new];
    d.url = [NSURL fileURLWithPath:[@"/sim/Downloads" stringByAppendingPathComponent:name]];
    d.source = @"Safari"; d.date = [NSDate dateWithTimeIntervalSince1970:when]; d.modified = d.date; d.size = size;
    return d;
}
static NSArray<DMDownload *> *Copies(NSArray<DMDownload *> *a) {   // (a search's results are other objects for the same files: DMSearchIndex)
    NSMutableArray *out = [NSMutableArray array];
    for (DMDownload *d in a) { DMDownload *c = Item(d.url.lastPathComponent, d.date.timeIntervalSince1970, d.size); [out addObject:c]; }
    return out;
}
static NSArray<DMDownload *> *Matching(NSArray<DMDownload *> *a, NSString *q) {
    NSMutableArray *out = [NSMutableArray array];
    for (DMDownload *d in a) if ([d.url.lastPathComponent.lowercaseString containsString:q]) [out addObject:d];
    return out;
}
static void Spin(double seconds) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; }

int main(void) {
    @autoreleasepool {
        DMDownloadsPanel *p = [DMDownloadsPanel new];
        p.list = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 344, 560)];
        p.panel = [UIView new];
        NSMutableArray<DMDownload *> *all = [NSMutableArray array];
        NSArray *words = @[@"report", @"photo", @"invoice", @"archive", @"notes"];
        for (int i = 0; i < 40; i++) [all addObject:Item([NSString stringWithFormat:@"%@-%02d.pdf", words[i % 5], i], 1700000000 - i * 60, 1000 + i)];
        // 1. the panel opens: 40 rows made
        NSArray *rows = [p fillList:all];
        CK(rows.count == 40 && p.rowsMade == 40 && gRowsInit == 40, "open: 40 rows made (%lu)", p.rowsMade);
        CK(((UIView *)rows[0]).frame.origin.y == 39 * 56.0, "the newest at the bottom, next to the stack");
        // 2. a search narrowing letter by letter (other objects, the same files): no row made
        unsigned long before = p.rowsMade;
        for (NSString *q in @[@"r", @"re", @"rep", @"repo", @"repor", @"report"]) {
            NSArray *res = Matching(Copies(all), q);
            NSArray *shown = [p fillList:res];
            CK(shown.count == res.count, "\"%s\": %lu rows for %lu results", q.UTF8String, (unsigned long)shown.count, (unsigned long)res.count);
            BOOL sameObjects = YES; for (NSUInteger i = 0; i < res.count; i++) if (((DMDownloadRow *)shown[i]).download != res[i]) sameObjects = NO;
            CK(sameObjects, "\"%s\": each row shows the listing's own item (menu:k / order use it)", q.UTF8String);
        }
        CK(p.rowsMade == before, "narrowing made %lu rows (0 expected)", p.rowsMade - before);
        // 3. cleared: the whole list back, no row made
        [p fillList:Copies(all)];
        CK(p.rowsMade == before, "cleared: %lu rows made (0 expected)", p.rowsMade - before);
        NSUInteger inList = 0; for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]]) inList++;
        CK(inList == 40, "the list holds its 40 rows only (%lu)", (unsigned long)inList);
        // 4. a file replaced under its name (another size) or a download still coming: a row of its own
        NSMutableArray *changed = [Copies(all) mutableCopy];
        changed[0] = Item(((DMDownload *)all[0]).url.lastPathComponent, ((DMDownload *)all[0]).date.timeIntervalSince1970, 99999);
        DMDownload *active = Item(@"coming.zip", 1700000100, 10); active.active = YES;
        [changed insertObject:active atIndex:0];
        before = p.rowsMade;
        [p fillList:changed];
        CK(p.rowsMade == before + 2, "a replaced file and a download coming: 2 rows made (%lu)", p.rowsMade - before);
        [p fillList:changed];
        CK(p.rowsMade == before + 3, "the download coming gets a new row each listing, the replaced file's is kept (%lu)", p.rowsMade - before);
        // 5. bounded: 300 other items listed over time keep at most MSBD_DL_ROW_POOL_MAX rows
        for (int round = 0; round < 6; round++) {
            NSMutableArray *batch = [NSMutableArray array];
            for (int i = 0; i < 50; i++) [batch addObject:Item([NSString stringWithFormat:@"batch%d-%02d.bin", round, i], 1600000000 - round * 1000 - i, 7)];
            [p fillList:batch];
        }
        CK(p.rowPool.count <= MSBD_DL_ROW_POOL_MAX, "the pool keeps %lu rows (at most %d)", (unsigned long)p.rowPool.count, MSBD_DL_ROW_POOL_MAX);

        // 6. the search's pause: fast typing lists once, after the last key; slow typing lists per key; cleared lists at once; closed never lists
        p.searchField = [UITextField new];
        gListings = 0;
        NSString *word = @"report";
        for (NSUInteger i = 1; i <= word.length; i++) { p.searchField.text = [word substringToIndex:i]; [p searchTyped]; Spin(0.04); }
        CK(gListings == 0, "while typing fast (every 40 ms): nothing listed yet (%lu)", gListings);
        Spin(0.3);
        CK(gListings == 1, "after the pause: listed once for 6 keys (%lu)", gListings);
        gListings = 0;
        for (NSUInteger i = 1; i <= 3; i++) { p.searchField.text = [word substringToIndex:i]; [p searchTyped]; Spin(0.25); }
        CK(gListings == 3, "typing slowly (every 250 ms): listed per key (%lu)", gListings);
        gListings = 0;
        p.searchField.text = @"rep"; [p searchTyped];
        p.searchField.text = @""; [p searchTyped];
        CK(gListings == 1, "cleared: listed at once (%lu)", gListings);
        Spin(0.3);
        CK(gListings == 1, "  ... and the key before it never lists after (%lu)", gListings);
        gListings = 0;
        p.searchField.text = @"inv"; [p searchTyped];
        [p searchChanged];   // (Return / Esc / the index arriving list at once)
        Spin(0.3);
        CK(gListings == 1, "listed at once by Return: the waiting one does not list again (%lu)", gListings);
        gListings = 0;
        p.searchField.text = @"note"; [p searchTyped];
        p.searchEdits++; p.panel = nil;   // (the panel closes: -dismissAnimated:)
        Spin(0.3);
        CK(gListings == 0, "the panel closed: a waiting search never lists (%lu)", gListings);
    }
    printf("%s  %d/%d simulation checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
