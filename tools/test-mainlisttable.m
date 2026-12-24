// Mac test of safe main-list row insertion and removal (common/MainListRows.h): proves that inserting or removing rows
// while PSUIPrefsListController's table is unmounted (cold launch -viewWillAppear:) or out of step with _specifiers/_groups
// never triggers UITableView beginUpdates/endUpdates (which throws Invalid_Number_Of_Sections), never reads the Apple Account
// row being filled off the main thread, respects the Accessibility group boundary, and rebuilds group indices + reloads cleanly.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#ifndef MAINLIST_HEADER
#define MAINLIST_HEADER "../common/MainListRows.h"
#endif
#include MAINLIST_HEADER

@interface FakeSpec : NSObject
@property (nonatomic, copy) NSString *ident;
@property (nonatomic) long long type;
@property (nonatomic) int reads;
@end
@implementation FakeSpec
- (NSString *)identifier { self.reads++; return self.ident; }
- (long long)cellType { self.reads++; return self.type; }
@end

@interface FakeTable : NSObject
@property (nonatomic) NSInteger sections;
@property (nonatomic, strong) id window;
@property (nonatomic) int reloadCalls;
@property (nonatomic) int beginUpdateCalls;
// (the group of updates UIKit keeps: what the table showed at its start or at a reload since, and the rows it was told about)
@property (nonatomic) NSInteger shown, told, depth, aborts;
@property (nonatomic, copy) NSInteger (^count)(void);
- (void)beginUpdates;
- (void)endUpdates;
@end
@implementation FakeTable
- (NSInteger)numberOfSections { return self.sections; }
- (void)reloadData { self.reloadCalls++; if (self.count) self.shown = self.count(); }
// (UIKit's rule: at the end of the outermost group the rows there are now = the rows shown + the ones it was told about, else it aborts)
- (void)beginUpdates { self.depth++; }
- (void)endUpdates { if (--self.depth) return; if (self.count && self.count() != self.shown + self.told) self.aborts++; self.shown = self.count ? self.count() : 0; self.told = 0; }
@end
#ifdef MSBD_NO_UPDATE_GROUP   // (the code before the repair does not know about the groups)
#define MSBDMLUpdatesBegin(l, t) ((void)(l), (void)(t))
#define MSBDMLUpdatesEnd(t) ((void)(t))
#endif

// Stand-in for PSUIPrefsListController with real _specifiers, _groups, _table ivars and Apple's metadata/update methods.
@interface FakeList : NSObject {
    NSMutableArray *_specifiers;
    NSMutableArray *_groups;
    FakeTable *_table;
}
@property (nonatomic, strong) id account;
@property (nonatomic, strong) NSMutableSet<NSString *> *byID;
@property (nonatomic) int createGroupCalls;
@property (nonatomic) int reloadCalls;
@property (nonatomic) int insertCalls;
@property (nonatomic) int removeCalls;
@property (nonatomic) int prepareMetadataCalls;
@property (nonatomic) int crashCount;
@property (nonatomic, strong) FakeTable *tableObj;
@end
@implementation FakeList
- (instancetype)init {
    if ((self = [super init])) {
        _byID = [NSMutableSet set];
        _table = [FakeTable new];
        _tableObj = _table;
    }
    return self;
}
- (id)_appleAccountSpecifier { return self.account; }
- (void)setRows:(NSMutableArray *)rows { _specifiers = rows; }
- (void)setGroupsRaw:(NSMutableArray *)groups { _groups = groups; }
- (NSMutableArray *)rawSpecs { return _specifiers; }
- (NSMutableArray *)rawGroups { return _groups; }
- (NSArray *)specifiers { return _specifiers; }
- (void)_addIdentifierForSpecifier:(id)sp {
    NSString *ident = [sp identifier];
    if (ident) [_byID addObject:ident];
}
- (void)_removeIdentifierForSpecifier:(id)sp {
    NSString *ident = [sp identifier];
    if (ident) [_byID removeObject:ident];
}
- (void)createGroupIndices {
    self.createGroupCalls++;
    NSMutableArray *g = [NSMutableArray array];
    for (NSUInteger i = 0; i < _specifiers.count; i++) {
        FakeSpec *sp = _specifiers[i];
        // Mirrors Apple's _createGroupIndices:: checks cellType ivar only (never reads identifier property dict).
        if (sp != self.account && sp.type == 0) [g addObject:@(i)];
    }
    _groups = g;
}
- (void)prepareSpecifiersMetadata {
    self.prepareMetadataCalls++;
    // Real Apple prepareSpecifiersMetadata walks every row's -identifier (racing _appleAccountSpecifier off-main).
    for (FakeSpec *sp in _specifiers) (void)[sp identifier];
    [self createGroupIndices];
}
- (void)reload {
    self.reloadCalls++;
    [_table reloadData];
    _table.sections = (NSInteger)_groups.count;
}
- (void)insertSpecifier:(id)spec atIndex:(NSInteger)index animated:(BOOL)animated {
    (void)animated;
    self.insertCalls++;
    NSInteger oldTableSections = _table.sections;
    // Mirrors PSListController _insertContiguousSpecifiers:atIndex:animated:
    if (index < 0 || index > (NSInteger)_specifiers.count) { self.crashCount++; return; }
    if (index == 0 && _specifiers.count > 0 && ((FakeSpec *)_specifiers[0]).type == 0 && ((FakeSpec *)spec).type != 0) {
        // Apple prepends an empty PSGroupCell at index 0 when inserting non-group at 0, changing section count.
        FakeSpec *eg = [FakeSpec new]; eg.ident = @"EMPTY_GROUP"; eg.type = 0;
        [_specifiers insertObject:eg atIndex:0];
        [_specifiers insertObject:spec atIndex:1];
    } else {
        [_specifiers insertObject:spec atIndex:(NSUInteger)index];
    }
    [self _addIdentifierForSpecifier:spec];
    [self createGroupIndices];
    _table.beginUpdateCalls++;
    NSInteger newSections = (NSInteger)_groups.count;
    // UITableView endUpdates aborts with Invalid_Number_Of_Sections when old table sections != new groups!
    if (oldTableSections != newSections || !_table.window) {
        self.crashCount++;
    }
}
- (void)removeSpecifier:(id)spec animated:(BOOL)animated {
    (void)animated;
    self.removeCalls++;
    NSInteger oldTableSections = _table.sections;
    NSUInteger idx = [_specifiers indexOfObjectIdenticalTo:spec];
    if (idx != NSNotFound) [_specifiers removeObjectAtIndex:idx];
    [self _removeIdentifierForSpecifier:spec];
    [self createGroupIndices];
    _table.beginUpdateCalls++;
    if (oldTableSections != (NSInteger)_groups.count || !_table.window) {
        self.crashCount++;
    }
}
@end

static FakeSpec *MakeSpec(NSString *ident, long long type) {
    FakeSpec *sp = [FakeSpec new]; sp.ident = ident; sp.type = type; return sp;
}
static NSMutableArray *Rows(NSString *s) {
    NSMutableArray *o = [NSMutableArray array];
    for (NSString *p in [s componentsSeparatedByString:@" "]) {
        NSArray *q = [p componentsSeparatedByString:@":"];
        [o addObject:MakeSpec(q[0], q.count > 1 ? [q[1] longLongValue] : 1)];
    }
    return o;
}

// What Settings itself does with its app rows when an app is installed or removed (-displayIdentifiersChanged, -refresh3rdPartyBundles and the block of
// -reloadAsyncSpecifiersWithCompletion:, read on 16.7.7 and 17.5.1): one group of updates around a removal and an insert; the insert goes through
// MacSettings.x's hook, `ours` is what that hook does.
@interface GroupList : FakeList
@end
@implementation GroupList
- (void)useTable { __weak GroupList *w = self; self.tableObj.count = ^NSInteger { return (NSInteger)w.rawSpecs.count; }; [self createGroupIndices]; self.tableObj.sections = (NSInteger)self.rawGroups.count; self.tableObj.shown = (NSInteger)self.rawSpecs.count; }
- (void)begin { MSBDMLUpdatesBegin(self, self.tableObj); [self.tableObj beginUpdates]; }
- (void)end { MSBDMLUpdatesEnd(self.tableObj); [self.tableObj endUpdates]; }
- (void)appleRemove:(id)sp { [self begin]; [self.rawSpecs removeObjectIdenticalTo:sp]; [self createGroupIndices]; self.tableObj.told--; [self end]; }
- (void)hookedInsert:(NSArray *)specs at:(NSInteger)index {
    if (MSBDMLInsertBatchIfDrifted(self, specs, index)) return;
    [self.rawSpecs insertObjects:specs atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange((NSUInteger)index, specs.count)]];
    [self createGroupIndices];
    [self begin]; self.tableObj.told += (NSInteger)specs.count; [self end];
}
@end

static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) {
    checks++;
    if (!ok) { fails++; printf("FAIL %s\n", what.UTF8String); }
}

int main(void) {
    @autoreleasepool {
        // 1. Pure group-count rules
        Check(MSBDMLGroupCount(@[]) == 0, @"empty list has 0 groups");
        Check(MSBDMLGroupCount(@[@0, @1, @0, @1, @1]) == 2, @"two leading/middle groups");
        Check(MSBDMLGroupCount(@[@0, @-1, @0, @1]) == 2, @"unread Apple Account cellType -1 is not a group");
        Check(MSBDMLGroupCount(@[@1, @1, @0, @1]) == 2, @"list missing leading group has implicit group + explicit group");
        Check(MSBDMLGroupCount(@[@0]) == 1, @"single group row has 1 group");

        // 2. Pure animated-insert safety predicate
        NSArray<NSNumber *> *valid2 = @[@0, @1, @0, @1, @1];
        Check(MSBDMLCanInsertAnimated(2, valid2, 2, 2, YES), @"mounted synced list with valid index > 0 is safe");
        Check(MSBDMLCanInsertAnimated(5, valid2, 2, 2, YES), @"inserting at count (end of list) is safe when synced");
        Check(!MSBDMLCanInsertAnimated(0, valid2, 2, 2, YES), @"index 0 before leading group is NOT safe for animated insert");
        Check(!MSBDMLCanInsertAnimated(-1, valid2, 2, 2, YES), @"negative index is NOT safe");
        Check(!MSBDMLCanInsertAnimated(6, valid2, 2, 2, YES), @"out-of-bounds index is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, @[], 0, 0, YES), @"empty list is NOT safe");
        Check(!MSBDMLCanInsertAnimated(1, @[@1, @0, @1], 2, 2, YES), @"list not starting with group is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, -1, 2, YES), @"nil _groups (-1) is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, 1, 2, YES), @"stale _groups (1 != 2) is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, 2, 0, YES), @"table with 0 sections (0 != 2) is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, 2, 1, YES), @"drifted table sections (1 != 2) is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, 2, -1, YES), @"missing/unreadable table (-1) is NOT safe");
        Check(!MSBDMLCanInsertAnimated(2, valid2, 2, 2, NO), @"unmounted table (window == nil during cold viewWillAppear) is NOT safe");

        // 3. Case A: Cold launch -viewWillAppear: (unmounted table, 0 sections, nil _groups)
        {
            FakeList *l = [FakeList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1 ControlCenter:1 MAC_SETTINGS_ACCESSIBILITY_GROUP:0 ACCESSIBILITY:1");
            FakeSpec *acct = r[1];
            [l setRows:r];
            l.account = acct;
            l.tableObj.sections = 0;
            l.tableObj.window = nil;
            FakeSpec *sb = MakeSpec(@"MAC_STATUS_BAR", 2);
            BOOL ok = MSBDMLInsertRow(l, sb, 4, @"MAC_SETTINGS_ACCESSIBILITY_GROUP");
            Check(ok, @"cold launch unmounted table: MSBDMLInsertRow succeeds");
            Check(l.crashCount == 0 && l.insertCalls == 0, @"cold launch unmounted table: never calls animated insertSpecifier");
            Check(l.createGroupCalls == 1 && l.reloadCalls == 1 && l.prepareMetadataCalls == 0, @"cold launch: uses createGroupIndices + reload (never prepareSpecifiersMetadata)");
            Check(acct.reads == 0, @"cold launch: Apple Account row never read");
            Check(l.tableObj.sections == 3 && l.rawGroups.count == 3, @"cold launch: table & _groups synced to 3 sections");
            Check(l.rawSpecs[4] == sb && [l.byID containsObject:@"MAC_STATUS_BAR"], @"cold launch: row spliced at index 4 and registered in _specifiersByID");
        }

        // 4. Case B: Drifted section count (MacSettings inserted kAccessibilityGroupID: 3 groups in _specifiers, 2 in _table)
        {
            FakeList *l = [FakeList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1 MAC_SETTINGS_ACCESSIBILITY_GROUP:0 ACCESSIBILITY:1");
            FakeSpec *acct = r[1];
            [l setRows:r];
            l.account = acct;
            [l setGroupsRaw:[@[@0, @2] mutableCopy]]; // stale: missing accessibility group
            l.tableObj.sections = 2;
            l.tableObj.window = [NSObject new];
            FakeSpec *sb = MakeSpec(@"MAC_STATUS_BAR", 2);
            // Requesting index 5 (before ACCESSIBILITY, after MAC_SETTINGS_ACCESSIBILITY_GROUP at 4): must move before group 4!
            BOOL ok = MSBDMLInsertRow(l, sb, 5, @"MAC_SETTINGS_ACCESSIBILITY_GROUP");
            Check(ok, @"drifted table: MSBDMLInsertRow succeeds");
            Check(l.crashCount == 0 && l.insertCalls == 0, @"drifted table: avoids beginUpdates/endUpdates crash");
            Check(l.rawSpecs[4] == sb && [((FakeSpec *)l.rawSpecs[5]).ident isEqualToString:@"MAC_SETTINGS_ACCESSIBILITY_GROUP"],
                  @"drifted table: Status Bar moved in front of MAC_SETTINGS_ACCESSIBILITY_GROUP");
            Check(l.tableObj.sections == 3 && l.rawGroups.count == 3, @"drifted table: table & _groups repaired to 3 sections");
            Check(acct.reads == 0 && l.prepareMetadataCalls == 0, @"drifted table: Apple Account row untouched");
        }

        // 5. Case C: Warm mounted synced table uses normal insertSpecifier path
        {
            FakeList *l = [FakeList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1 ControlCenter:1");
            FakeSpec *acct = r[1];
            [l setRows:r];
            l.account = acct;
            [l createGroupIndices];
            l.tableObj.sections = 2;
            l.tableObj.window = [NSObject new];
            l.createGroupCalls = 0;
            FakeSpec *sb = MakeSpec(@"MAC_STATUS_BAR", 2);
            BOOL ok = MSBDMLInsertRow(l, sb, 4, @"MAC_SETTINGS_ACCESSIBILITY_GROUP");
            Check(ok, @"warm synced table: MSBDMLInsertRow succeeds");
            Check(l.crashCount == 0 && l.insertCalls == 1, @"warm synced table: uses normal insertSpecifier:atIndex:animated:");
            Check(l.rawSpecs[4] == sb && l.tableObj.sections == 2, @"warm synced table: row inserted cleanly");
            Check(acct.reads == 0, @"warm synced table: Apple Account row untouched");
        }

        // 6. Case D: Empty or non-group-leading list refuses cleanly (no crash, no mutation)
        {
            FakeList *l = [FakeList new];
            [l setRows:[NSMutableArray array]];
            FakeSpec *sb = MakeSpec(@"MAC_STATUS_BAR", 2);
            Check(!MSBDMLInsertRow(l, sb, 0, nil), @"empty list returns NO");
            Check(l.rawSpecs.count == 0 && l.insertCalls == 0 && l.crashCount == 0, @"empty list untouched");

            [l setRows:Rows(@"General:1 ControlCenter:1")];
            Check(!MSBDMLInsertRow(l, sb, 1, nil), @"non-group-leading list returns NO");
            Check(l.rawSpecs.count == 2 && l.insertCalls == 0 && l.crashCount == 0, @"non-group-leading list untouched");
        }

        // 7. Case E: Safe removal on unmounted/drifted vs mounted synced table
        {
            FakeList *l = [FakeList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 PL_GRP:0 MSBD_PL_MacStatusBarPrefs:1");
            FakeSpec *acct = r[1], *pl = r[3];
            [l setRows:r];
            l.account = acct;
            l.tableObj.sections = 0;
            l.tableObj.window = nil;
            BOOL ok = MSBDMLRemoveRow(l, pl);
            Check(ok, @"unmounted table: MSBDMLRemoveRow succeeds");
            Check(l.crashCount == 0 && l.removeCalls == 0, @"unmounted table: never calls animated removeSpecifier");
            Check(l.rawSpecs.count == 3 && l.tableObj.sections == 2 && acct.reads == 0, @"unmounted table: row removed, synced, Apple Account untouched");
            // Never removes leading group at index 0
            Check(!MSBDMLRemoveRow(l, r[0]), @"refuses removing leading group cell at index 0");
            // Warm synced remove
            l.tableObj.window = [NSObject new];
            FakeSpec *extra = MakeSpec(@"EXTRA_ROW", 1);
            [l.rawSpecs addObject:extra];
            Check(MSBDMLRemoveRow(l, extra) && l.removeCalls == 1 && l.crashCount == 0, @"warm synced table: uses normal removeSpecifier");
        }

        // 8. Case F: Batch insert safe fallback for MacSettings.x when table is drifted
        {
            FakeList *l = [FakeList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1");
            FakeSpec *acct = r[1];
            [l setRows:r];
            l.account = acct;
            l.tableObj.sections = 1; // drifted (1 != 2)
            l.tableObj.window = [NSObject new];
            FakeSpec *vpn = MakeSpec(@"VPN", 1);
            BOOL handled = MSBDMLInsertBatchIfDrifted(l, @[vpn], 4);
            Check(handled, @"drifted table: MSBDMLInsertBatchIfDrifted takes over safely");
            Check(l.crashCount == 0 && l.rawSpecs.count == 5 && l.rawSpecs[4] == vpn && l.tableObj.sections == 2 && acct.reads == 0,
                  @"drifted table: batch spliced cleanly, synced to 2 sections, Apple Account untouched");
            // Now synced: returns NO so normal %orig runs
            FakeSpec *eth = MakeSpec(@"ETHERNET", 1);
            Check(!MSBDMLInsertBatchIfDrifted(l, @[eth], 4), @"synced table: MSBDMLInsertBatchIfDrifted returns NO (lets %orig run)");
        }

        // 9. Case G: Settings' own group of updates (an app installed or removed: iPadOS 16.6, Preferences-2026-12-23-175209.ips, "invalid number of rows").
        //    Nothing is put in by ourselves and nothing is redrawn in the middle of it, on screen or not, with a section of its own or without.
        for (int c = 0; c < 6; c++) {
            BOOL onScreen = c & 1; int kind = c / 2;   // (0: one app gone, another there; 1: the first app ever, with its section; 2: two groups inside each other)
            GroupList *l = [GroupList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1 APPS_GRP:0 AppA:1 AppB:1");
            if (kind == 1) [r removeObjectsInRange:NSMakeRange(4, 3)];
            FakeSpec *acct = r[1];
            [l setRows:r]; l.account = acct; l.tableObj.window = onScreen ? [NSObject new] : nil;
            [l useTable];
            NSString *what = [NSString stringWithFormat:@"Settings' own update (%@, kind %d)", onScreen ? @"on screen" : @"behind a page", kind];
            if (kind == 2) [l begin];
            [l begin];
            NSArray *in = kind == 1 ? Rows(@"APPS_GRP:0 AppC:1") : Rows(@"AppC:1");
            if (kind != 1) [l appleRemove:r[5]];
            [l hookedInsert:in at:kind == 1 ? 4 : 5];
            [l end];
            if (kind == 2) [l end];
            Check(l.tableObj.aborts == 0, [what stringByAppendingString:@": the rows add up, no abort"]);
            Check(l.tableObj.reloadCalls == 0, [what stringByAppendingString:@": not redrawn in the middle"]);
            Check([l.rawSpecs containsObject:in.lastObject] && l.rawSpecs.count == (kind == 1 ? 6u : 7u) && acct.reads == 0, [what stringByAppendingString:@": the list is right"]);
            // (after it everything is as before: a list behind a page is put right by ourselves, GitHub #27)
            FakeSpec *vpn = MakeSpec(@"VPN", 1);
            l.tableObj.window = nil;
            Check(MSBDMLInsertBatchIfDrifted(l, @[vpn], 4) && l.rawSpecs[4] == vpn && l.tableObj.reloadCalls == 1, [what stringByAppendingString:@": the next insert outside it is ours again"]);
        }
        // 10. Case H: the list was out of step before the group began (GitHub #27): still put right by ourselves
        {
            GroupList *l = [GroupList new];
            NSMutableArray *r = Rows(@"ACC_GRP:0 APPLE_ACCOUNT:1 GEN_GRP:0 General:1");
            [l setRows:r]; l.account = r[1]; l.tableObj.window = [NSObject new];
            [l useTable]; l.tableObj.sections = 1; l.tableObj.shown = 2;
            [l begin];
            Check(MSBDMLInsertBatchIfDrifted(l, @[MakeSpec(@"VPN", 1)], 4), @"out of step before the group: ours takes over");
            [l end];
            Check(l.tableObj.aborts == 0 && l.tableObj.sections == 2, @"out of step before the group: no abort, in step after it");
        }
    }
    printf("test-mainlisttable: %d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
