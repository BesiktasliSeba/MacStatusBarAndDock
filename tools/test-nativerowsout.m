// Mac test of Apple's rows taken out of Apple's own Settings pages (common/NativeEmbed.h MSNEHideRows; macsettings/NativeRows.x; brief 0478b): the real
// code on a stand-in for Settings' list: rows in an array, a lookup by name beside it, the table's rows told by the remove call.
#import "../common/NativeEmbed.h"
static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) { fails++; printf("FAIL %s\n", what.UTF8String); } }
@interface Row : NSObject
@property (nonatomic, copy) NSString *identifier;
@end
@implementation Row
@end
@interface List : UIViewController {
@public
    NSArray<NSString *> *names;               // (what Apple's page makes its list of)
    NSMutableArray<Row *> *rows;
    NSMutableDictionary<NSString *, Row *> *byName;
    int removes, missed, reloads;
    BOOL hooked, neverRenews, throws;
}
@end
@implementation List
- (instancetype)initWith:(NSArray *)n { if ((self = [super init])) { names = n; [self build]; [self renew]; } return self; }
- (void)build { rows = [NSMutableArray array]; for (NSString *n in names) { Row *r = [Row new]; r.identifier = n; [rows addObject:r]; } }
- (void)renew { byName = [NSMutableDictionary dictionary]; for (Row *r in rows) byName[r.identifier] = r; }
- (NSArray *)specifiers { return [rows copy]; }
- (id)specifierForID:(NSString *)i { return byName[i]; }
- (void)removeSpecifier:(Row *)r animated:(BOOL)a {
    if (throws) [NSException raise:@"Table" format:@"not in step"];
    removes++;
    if ([rows indexOfObjectIdenticalTo:r] == NSNotFound) { missed++; return; }   // (as Apple's: a row it does not have takes out nothing)
    [rows removeObjectIdenticalTo:r]; [byName removeObjectForKey:r.identifier];
}
- (void)reloadSpecifiers {
    reloads++;
    if (reloads > 20) { printf("FAIL reloads for ever\n"); exit(1); }
    [self build];
    if (!neverRenews) [self renew];
    if (hooked) MSNEHideRows(self, @[@"POINTER_CONTROL"]);   // (as NativeRows.x's hook of it)
}
- (NSString *)left { return [[rows valueForKey:@"identifier"] componentsJoinedByString:@" "]; }
@end
int main(void) {
    @autoreleasepool {
        NSArray *n = @[@"VOICEOVER", @"TOUCH", @"POINTER_CONTROL", @"KEYBOARDS"];
        for (int hooked = 0; hooked < 2; hooked++) {
            NSString *h = hooked ? @" (its reload hooked)" : @"";
            List *l = [[List alloc] initWith:n]; l->hooked = hooked;
            MSNEHideRows(l, @[@"POINTER_CONTROL"]);
            Check([[l left] isEqualToString:@"VOICEOVER TOUCH KEYBOARDS"] && !l->reloads && l->removes == 1, [@"a page as it was made: the row out, nothing built again" stringByAppendingString:h]);
            MSNEHideRows(l, @[@"POINTER_CONTROL"]);
            Check([[l left] isEqualToString:@"VOICEOVER TOUCH KEYBOARDS"] && !l->reloads && l->removes == 1, [@"asked again: nothing to do" stringByAppendingString:h]);
            // opened a second time on 18.5: new rows, the lookup still has the old ones
            l = [[List alloc] initWith:n]; l->hooked = hooked; [l build];
            MSNEHideRows(l, @[@"POINTER_CONTROL"]);
            Check([[l left] isEqualToString:@"VOICEOVER TOUCH KEYBOARDS"] && l->reloads == 1 && !l->missed, [NSString stringWithFormat:@"a lookup older than the list: built anew once, the row out%@: %@, reloads %d, missed %d", h, [l left], l->reloads, l->missed]);
            // a page whose lookup is never renewed: tried once, never for ever
            l = [[List alloc] initWith:n]; l->hooked = hooked; l->neverRenews = YES; [l build];
            MSNEHideRows(l, @[@"POINTER_CONTROL"]);
            Check(l->reloads == 1 && l->rows.count == 4, [NSString stringWithFormat:@"a lookup never renewed: one try%@ (%d)", h, l->reloads]);
            MSNEHideRows(l, @[@"POINTER_CONTROL"]);
            Check(l->reloads == 2, [@"... and one more the next time the page comes up" stringByAppendingString:h]);
        }
        List *l = [[List alloc] initWith:n]; [l build];
        MSNEHideRows(l, @[@"POINTERS"]);
        Check(l->rows.count == 4 && !l->reloads && !l->removes, @"a row the page does not have: nothing done, nothing built again");
        l = [[List alloc] initWith:@[@"Text", @"HardwareKeyboard"]];
        MSNEHideRows(l, @[@"Hardware Keyboard", @"HardwareKeyboard"]);
        Check([[l left] isEqualToString:@"Text"], @"the keyboard row by its name of 18");
        l = [[List alloc] initWith:@[@"Text", @"Hardware Keyboard"]];
        MSNEHideRows(l, @[@"Hardware Keyboard", @"HardwareKeyboard"]);
        Check([[l left] isEqualToString:@"Text"], @"... and by its name of 15 to 17");
        l = [[List alloc] initWith:n]; l->throws = YES; [l build];
        MSNEHideRows(l, @[@"POINTER_CONTROL"]);
        Check(l->rows.count == 4, @"a remove call that throws: Apple's row stays, nothing else happens");
        l = [[List alloc] initWith:n]; [l build];
        MSNEHideRows(l, @[@"POINTER_CONTROL"]);
        Check(l->rows.count == 3 && l->reloads == 1, @"after that another page is served as ever");
        MSNEHideRows((UIViewController *)[NSObject new], @[@"POINTER_CONTROL"]);
        MSNEHideRows(nil, @[@"POINTER_CONTROL"]);
        Check(YES, @"no list: nothing");
    }
    printf("%s test-nativerowsout: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails ? 1 : 0;
}
