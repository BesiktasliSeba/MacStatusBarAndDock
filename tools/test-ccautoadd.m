// Mac test of common/CCAutoAdd.h (run by test-ccautoadd.sh): RAM & CPU put in Control Center by itself, once per iPad, where there is room.
#import <Foundation/Foundation.h>
#include "../common/CCAutoAdd.h"
#include "ccmodules-fixture.h"   // (the real lists of the test iPads, private: crash-fixtures/installed/<iPad>/ccmodules.txt)

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static NSDictionary *Tile(NSString *uid, NSString *mid, NSString *size) {   // (a tile as 18.5 saves it, ControlsIconState.plist)
    return @{@"allowsExternalSuggestions": @YES, @"allowsSuggestions": @YES, @"displayIdentifier": uid, @"gridSize": size, @"iconType": @"custom",
             @"elements": @[@{@"containerBundleIdentifier": @"com.apple.springboard", @"dataSourceUniqueIdentifier": [uid stringByAppendingString:@"-E"], @"elementType": @"module", @"moduleIdentifier": mid}]};
}

int main(int argc, char **argv) {
    const char *installed = argc > 1 ? argv[1] : "crash-fixtures/installed";
    @autoreleasepool {
        // ---- once only: the marker ----
        CHECK(MSBDCCAutoAddDue(nil, nil, @"1.7.7"), "a new install (no marker): due");
        CHECK(!MSBDCCAutoAddDue(@"added", nil, @"1.7.7"), "added before: never again");
        CHECK(!MSBDCCAutoAddDue(@"there", nil, @"1.7.8"), "it was there: never, not after an update either");
        CHECK(!MSBDCCAutoAddDue(@"removed", nil, @"1.7.8") && !MSBDCCAutoAddDue(@"memory-magic", nil, @"1.7.8"), "removed before, or Memory Magic's tile: never");
        CHECK(!MSBDCCAutoAddDue(@1, nil, @"1.7.7") && !MSBDCCAutoAddDue(@"", nil, @"1.7.7"), "any marker at all: done (not looked at again)");
        CHECK(!MSBDCCAutoAddDue(nil, @"1.7.7", @"1.7.7"), "no room for this version: not looked at again in it");
        CHECK(MSBDCCAutoAddDue(nil, @"1.7.7", @"1.7.8"), "no room for 1.7.7: looked at again after the update");
        CHECK(MSBDCCAutoAddDue(nil, @"1.7.7", nil) && MSBDCCAutoAddDue(nil, @7, @"1.7.7"), "an unread version or a damaged record: due (the look itself waits for the version)");

        // ---- what the user's lists say: lists shaped as KT's own (1 Nov 2026): Apple's modules, ours and Memory Magic's as there, com.example.* for
        // the other tweaks' modules (the real lists of the iPad 2 and the M1 are private: run on too below, a SKIP without them) ----
        NSArray *ipad2 = @[@"com.apple.control-center.ConnectivityModule", @"com.apple.mediaremote.controlcenter.nowplaying", @"com.apple.control-center.OrientationLockModule",
            @"com.apple.mediaremote.controlcenter.airplaymirroring", @"com.apple.control-center.DisplayModule", @"com.apple.mediaremote.controlcenter.audio", @"com.example.ccmodule1",
            @"com.apple.control-center.MuteModule", @"com.example.ccmodule2", @"com.apple.control-center.CameraModule", @"com.apple.replaykit.controlcenter.screencapture",
            @"com.apple.control-center.LowPowerModule", @"com.apple.springboard.ContinuousExposeModule", kMSBDMemoryMagicID, @"com.example.ccmodule3"];
        NSArray *ipad2Off = @[@"com.apple.BarcodeSupport.NFCControlCenterModule", @"com.apple.control-center.FlashlightModule", @"com.apple.control-center.QuickNoteModule",
            @"com.apple.donotdisturb.DoNotDisturbModule", @"com.apple.FocusUIModule", @"com.apple.shazamkit.controlcenter.ShazamModule", @"com.apple.springboard.SensitiveUIModule"];
        void (^Pad2Lists)(NSArray *, NSArray *, const char *) = ^(NSArray *on, NSArray *off, const char *what) {   // (the iPad 2's: Memory Magic's tile in its list)
            CHECK(on.count && MSBDCCAutoAddListState(on, off, YES) == kMSBDCCListMemoryMagic, "%s, iPad 2 (16.7.7): Memory Magic's tile with ours drawn over it: the user has it", what);
            CHECK(on.count && MSBDCCAutoAddListState(on, off, NO) == kMSBDCCListAbsent, "%s:  ... Memory Magic not loading, or our tile not drawn over it: absent", what);
            CHECK(on.count && MSBDCCAutoAddListState(on, [(off ?: @[]) arrayByAddingObject:kMSBDCCModuleID], YES) == kMSBDCCListRemoved, "%s: taken out in Settings before (disabled): removed, before Memory Magic counts", what);
            NSArray *withOurs = MSBDCCAutoAddList(on);
            CHECK(on.count && withOurs.count == on.count + 1 && [withOurs.lastObject isEqual:kMSBDCCModuleID] && [[withOurs subarrayWithRange:NSMakeRange(0, on.count)] isEqualToArray:on],
                  "%s: at the end of the list, every other control in its order (the SSH control among them, untouched)", what);
        };
        Pad2Lists(ipad2, ipad2Off, "the lists shaped as the iPad 2's");
        NSArray *ipad17 = @[@"com.apple.control-center.ConnectivityModule", @"com.apple.mediaremote.controlcenter.nowplaying", @"com.apple.control-center.MuteModule",
            @"com.apple.control-center.FlashlightModule", @"com.apple.control-center.QuickNoteModule", kMSBDCCModuleID, @"com.apple.control-center.CameraModule"];
        CHECK(MSBDCCAutoAddListState(ipad17, @[@"com.apple.FocusUIModule"], YES) == kMSBDCCListThere, "17.5: RAM & CPU in the list: there");
        NSArray *m1 = @[@"com.apple.control-center.ConnectivityModule", @"com.apple.control-center.LowPowerModule", kMSBDCCModuleID, @"com.example.ccmodule3"];
        CHECK(MSBDCCAutoAddListState(m1, @[kMSBDMemoryMagicID, @"com.example.ccmodule4"], YES) == kMSBDCCListThere, "M1 (15.6.1): ours in Memory Magic's old place, Memory Magic disabled: there");
        CHECK(MSBDCCAutoAddListState(@[@"com.apple.control-center.MuteModule"], @[], YES) == kMSBDCCListAbsent, "Apple's own list: absent");
        CHECK(MSBDCCAutoAddListState(nil, nil, YES) == kMSBDCCListAbsent && MSBDCCAutoAddListState((NSArray *)@{}, (NSArray *)@"x", YES) == kMSBDCCListAbsent, "no lists, or not lists: absent");
        CHECK([MSBDCCAutoAddDoneReason(kMSBDCCListThere) isEqualToString:@"there"] && [MSBDCCAutoAddDoneReason(kMSBDCCListRemoved) isEqualToString:@"removed"]
              && [MSBDCCAutoAddDoneReason(kMSBDCCListMemoryMagic) isEqualToString:@"memory-magic"] && !MSBDCCAutoAddDoneReason(kMSBDCCListAbsent), "the marker says why");

        // ---- the add: where Settings' + puts a control (the end of the list: Pad2Lists above) ----
        CHECK(MSBDCCAutoAddList(ipad17) == nil && MSBDCCAutoAddList(nil) == nil && MSBDCCAutoAddList((NSArray *)@{}) == nil, "there already, no list, or not a list: nothing");
        CHECK([MSBDCCAutoAddList(@[]) isEqualToArray:@[kMSBDCCModuleID]], "an empty list: ours alone");

        // ---- 18: the layout has a tile of ours ----
        NSDictionary *a12z = @{@"displayName": @"Control Center Root", @"uniqueIdentifier": @"control-center-root", @"buttonBar": @[],
            @"iconLists": @[@[Tile(@"A", @"com.apple.control-center.ConnectivityModule", @"medium"), Tile(@"B", @"com.apple.control-center.LowPowerModule", @"small"),
                              Tile(@"C", kMSBDCCModuleID, @"smallWide"), Tile(@"D", kMSBDCCSSHModuleID, @"small")], @[Tile(@"E", @"com.apple.mediaremote.controlcenter.nowplaying", @"largeExtraTall")]],
            @"listUniqueIdentifiers": @[@"P1", @"P2"]};
        CHECK(MSBDCCAutoAddLayoutHasOurs(a12z, 0), "A12Z (18.5): RAM & CPU on page 1: there");
        NSDictionary *noOurs = @{@"iconLists": @[@[Tile(@"A", @"com.apple.control-center.ConnectivityModule", @"medium"), Tile(@"D", kMSBDCCSSHModuleID, @"small")]]};
        CHECK(!MSBDCCAutoAddLayoutHasOurs(noOurs, 0), "only the SSH control: not ours");
        CHECK(MSBDCCAutoAddLayoutHasOurs(@{@"iconLists": @[@[]], @"ignored": @[Tile(@"Z", kMSBDCCModuleID, @"smallWide")]}, 0), "kept in another list of the layout: there");
        CHECK(!MSBDCCAutoAddLayoutHasOurs(nil, 0) && !MSBDCCAutoAddLayoutHasOurs(@"x", 0) && !MSBDCCAutoAddLayoutHasOurs(@{}, 0), "no layout: not there");

        // ---- the package's removal: the marker goes where the removal takes RAM & CPU out of Control Center (1.7.7, the 17.5's reinstall) ----
        // (KT's 17.5, 1 Nov: CCSupport's file with ours at 10 of 15, Apple's own file without it)
        NSDictionary *cc17 = @{@"disabled-module-identifiers": @[@"com.apple.FocusUIModule"], @"module-identifiers": [ipad17 arrayByAddingObject:@"com.apple.springboard.SensitiveUIModule"],
                               @"userenabled-fixed-module-identifiers": @[], @"version": @2};
        NSDictionary *apple17 = @{@"disabled-module-identifiers": @[], @"module-identifiers": @[@"com.apple.control-center.MuteModule", @"com.apple.control-center.CameraModule"],
                                  @"userenabled-fixed-module-identifiers": @[@"com.apple.Home.ControlCenter"], @"version": @2};
        CHECK(MSBDCCAutoAddForgetOnRemoval(@"there", @[apple17, cc17], nil), "17.5: \"there\", ours in CCSupport's list: the marker goes (the reinstall puts it back)");
        CHECK(MSBDCCAutoAddForgetOnRemoval(@"added", @[cc17], nil), "\"added\", ours in the list: the marker goes");
        CHECK(!MSBDCCAutoAddForgetOnRemoval(@"removed", @[cc17], nil) && !MSBDCCAutoAddForgetOnRemoval(@"memory-magic", @[cc17], nil), "\"removed\" and \"memory-magic\" always stay");
        CHECK(!MSBDCCAutoAddForgetOnRemoval(nil, @[cc17], nil) && !MSBDCCAutoAddForgetOnRemoval(@1, @[cc17], a12z), "no marker, or a damaged one: nothing to forget");
        NSDictionary *userOut = @{@"disabled-module-identifiers": @[@"com.apple.FocusUIModule", kMSBDCCModuleID], @"module-identifiers": ipad17};
        CHECK(!MSBDCCAutoAddForgetOnRemoval(@"there", @[userOut], nil), "\"there\" but the user took it out since (a disabled control): kept, never back");
        CHECK(!MSBDCCAutoAddForgetOnRemoval(@"there", @[cc17, @{@"disabled-module-identifiers": @[kMSBDCCModuleID]}], nil), "  ... disabled in the other file: kept (the user's removal wins)");
        CHECK(!MSBDCCAutoAddForgetOnRemoval(@"there", @[apple17], nil), "\"there\", ours in no list: kept (the removal takes nothing out)");
        CHECK(MSBDCCAutoAddForgetOnRemoval(@"there", @[@{@"userenabled-fixed-module-identifiers": @[kMSBDCCModuleID]}], nil), "ours among the enabled fixed controls: goes");
        CHECK(MSBDCCAutoAddForgetOnRemoval(@"there", @[], a12z) && !MSBDCCAutoAddForgetOnRemoval(@"there", @[], noOurs), "18: a tile of ours in the layout: goes; none: kept");
        CHECK(!MSBDCCAutoAddForgetOnRemoval(@"there", nil, nil) && !MSBDCCAutoAddForgetOnRemoval(@"there", (NSArray *)@"x", @[]) && !MSBDCCAutoAddForgetOnRemoval(@"there", @[@"x", @3], nil),
              "no lists, or lists that are not dictionaries: kept");

        // ---- room: Apple's Control Center (15-17) ----
        NSString *why = nil;
        MSBDCCAppleGrid g = { YES, 6, 6, 600.0, 84.0, 52.0, {1366.0, 1024.0} };
        CHECK(MSBDCCAppleGridRoom(g, &why) && [why hasPrefix:@"a free place"], "a free 2 x 1 place in the rows there, fits both ways: room (%s)", why.UTF8String);
        g.rowsWith = 7;
        CHECK(MSBDCCAppleGridRoom(g, &why) && [why hasPrefix:@"one more row"], "one more row, still on the screen in landscape: room (%s)", why.UTF8String);
        MSBDCCAppleGrid small = { YES, 7, 8, 640.0, 84.0, 52.0, {1024.0, 768.0} };
        CHECK(!MSBDCCAppleGridRoom(small, &why) && [why containsString:@"scroll"], "9.7-inch: one more row would go past the landscape height: no room (%s)", why.UTF8String);
        small.rowsWith = 7;
        CHECK(MSBDCCAppleGridRoom(small, &why), "  ... the same grid with a free place in its rows: room");
        MSBDCCAppleGrid scrolls = { YES, 9, 9, 800.0, 84.0, 52.0, {1024.0, 768.0} };
        CHECK(!MSBDCCAppleGridRoom(scrolls, &why), "it scrolls in landscape already: no room, not even in a free place");
        MSBDCCAppleGrid moved = g; moved.othersStay = NO;
        CHECK(!MSBDCCAppleGridRoom(moved, &why) && [why containsString:@"move"], "ours would move another control: no room");
        MSBDCCAppleGrid twoRows = g; twoRows.rowsWith = 8;
        CHECK(!MSBDCCAppleGridRoom(twoRows, &why), "two more rows: no room");
        MSBDCCAppleGrid edge = { YES, 6, 7, 1024.0 - 84.0 - 52.0, 84.0, 52.0, {1366.0, 1024.0} };
        CHECK(MSBDCCAppleGridRoom(edge, &why), "exactly the landscape height: room");
        edge.contentNow += 0.6;
        CHECK(!MSBDCCAppleGridRoom(edge, &why), "  ... 0.6 pt more: no room");
        MSBDCCAppleGrid bad1 = g; bad1.rowPitch = 0; MSBDCCAppleGrid bad2 = g; bad2.heights[1] = 0; MSBDCCAppleGrid bad3 = g; bad3.rowsNow = 0; MSBDCCAppleGrid bad4 = g; bad4.rowsWith = 5;
        MSBDCCAppleGrid bad5 = g; bad5.contentNow = NAN;
        CHECK(!MSBDCCAppleGridRoom(bad1, &why) && !MSBDCCAppleGridRoom(bad2, &why) && !MSBDCCAppleGridRoom(bad3, &why) && !MSBDCCAppleGridRoom(bad4, &why) && !MSBDCCAppleGridRoom(bad5, &why)
              && [why containsString:@"not told"], "measures that do not add up: not told, no room");

        // ---- room: BigSurCenter (15/16) ----
        MSBDCCBSCGrid b = { 9, 4, 835.0, 85.0, 888.0 };
        CHECK(MSBDCCBSCGridRoom(b, &why) && [why hasPrefix:@"the last row's free place"], "9 tiles, 4 to a row: the last row's free place (%s)", why.UTF8String);
        b.tiles = 12;
        CHECK(!MSBDCCBSCGridRoom(b, &why) && [why containsString:@"scroll"], "12 tiles, the last row full, one more row past the limit: no room (%s)", why.UTF8String);
        b.needNow = 700.0;
        CHECK(MSBDCCBSCGridRoom(b, &why) && [why hasPrefix:@"one more row"], "  ... with the panel short of its limit by more than a row: room");
        MSBDCCBSCGrid over = { 13, 4, 960.0, 85.0, 888.0 };
        CHECK(!MSBDCCBSCGridRoom(over, &why) && [why containsString:@"scrolls already"], "the panel scrolls already: no room, not even in the last row's free place");
        MSBDCCBSCGrid exact = { 8, 4, 803.0, 85.0, 888.0 };
        CHECK(MSBDCCBSCGridRoom(exact, &why), "one more row to exactly the limit: room");
        MSBDCCBSCGrid b0 = b; b0.columns = 0; MSBDCCBSCGrid b1 = b; b1.tiles = 0; MSBDCCBSCGrid b2 = b; b2.cap = 0; MSBDCCBSCGrid b3 = b; b3.rowPitch = NAN;
        CHECK(!MSBDCCBSCGridRoom(b0, &why) && !MSBDCCBSCGridRoom(b1, &why) && !MSBDCCBSCGridRoom(b2, &why) && !MSBDCCBSCGridRoom(b3, &why) && [why containsString:@"not told"],
              "BigSurCenter's measures that do not add up: not told, no room");

        // ---- the same on the real lists of the iPad 2 and the M1 (private: crash-fixtures/installed/<iPad>/ccmodules.txt, not in the public tree) ----
        if (!MSBDTestCCFixturesHere(installed)) printf("SKIP  the real Control Center lists of the iPad 2 and the M1: %s is not here (private)\n", installed);
        else {
            Pad2Lists(MSBDTestCCListIDs(installed, "167-ipad2", "enabled"), MSBDTestCCListIDs(installed, "167-ipad2", "disabled"), "the iPad 2's real lists (installed/167-ipad2/ccmodules.txt)");
            NSArray *on = MSBDTestCCListIDs(installed, "156-m1", "nov1-enabled"), *off = MSBDTestCCListIDs(installed, "156-m1", "nov1-disabled");
            CHECK(on.count && off.count && MSBDCCAutoAddListState(on, off, YES) == kMSBDCCListThere, "the M1's real lists of 1 Nov (installed/156-m1/ccmodules.txt): ours in Memory Magic's old place, Memory Magic disabled: there");
        }

        // ---- 1.9.0 (274): the Calculator control, put in Control Center by the same look with markers of its own ----
        NSString *calc = kMSBDCCCalculatorModuleID;
        CHECK(![kMSBDCCAutoAddCalcDone isEqualToString:kMSBDCCAutoAddDone] && ![kMSBDCCAutoAddCalcNoRoom isEqualToString:kMSBDCCAutoAddNoRoom], "the Calculator's markers are its own (RAM & CPU's untouched)");
        CHECK(MSBDCCAutoAddDue(nil, nil, @"1.9.0") && !MSBDCCAutoAddDue(@"added", nil, @"1.9.0") && !MSBDCCAutoAddDue(@"removed", nil, @"1.9.1"), "Calculator: due once; added or removed before: never again, not after an update either");
        CHECK(!MSBDCCAutoAddDue(nil, @"1.9.0", @"1.9.0") && MSBDCCAutoAddDue(nil, @"1.9.0", @"1.9.1"), "Calculator: no room for 1.9.0: not again in it, looked at again after the update (it waits in Settings > Control Center meanwhile)");
        CHECK(MSBDCCAutoAddListStateOf(calc, ipad17, @[@"com.apple.FocusUIModule"], NO) == kMSBDCCListAbsent, "Calculator: not in the 17.5's list: absent (RAM & CPU there changes nothing)");
        CHECK(MSBDCCAutoAddListStateOf(calc, [ipad17 arrayByAddingObject:calc], @[], NO) == kMSBDCCListThere, "Calculator in the list: there");
        CHECK(MSBDCCAutoAddListStateOf(calc, ipad17, @[@"com.apple.FocusUIModule", calc], NO) == kMSBDCCListRemoved, "Calculator taken out by the user (a disabled control): removed, never back");
        CHECK(MSBDCCAutoAddListStateOf(calc, ipad2, ipad2Off, YES) == kMSBDCCListAbsent, "Calculator: Memory Magic's tile counts for RAM & CPU only");
        CHECK(MSBDCCAutoAddListStateOf(nil, ipad2, ipad2Off, YES) == kMSBDCCListAbsent && MSBDCCAutoAddListStateOf(calc, nil, nil, NO) == kMSBDCCListAbsent, "no control or no lists: absent");
        NSArray *withCalc = MSBDCCAutoAddListWith(ipad2, calc);
        CHECK(withCalc.count == ipad2.count + 1 && [withCalc.lastObject isEqual:calc] && [[withCalc subarrayWithRange:NSMakeRange(0, ipad2.count)] isEqualToArray:ipad2], "Calculator: at the end of the list, every other control in its order (nothing pushed or moved)");
        CHECK(MSBDCCAutoAddListWith([ipad2 arrayByAddingObject:calc], calc) == nil && MSBDCCAutoAddListWith(ipad2, nil) == nil && MSBDCCAutoAddListWith(nil, calc) == nil, "Calculator there already, or nothing to add: nothing");
        CHECK([MSBDCCAutoAddList(ipad2) isEqualToArray:MSBDCCAutoAddListWith(ipad2, kMSBDCCModuleID)], "RAM & CPU's add is the same rule");
        // room for a 1 x 1 in Apple's grid (15-17): the same rule as RAM & CPU's (a free place, or one more row that still fits)
        MSBDCCAppleGrid free1 = { YES, 6, 6, 600.0, 84.0, 52.0, {1366.0, 1024.0} };
        CHECK(MSBDCCAppleGridRoom(free1, &why), "Calculator: a free 1 x 1 place in the rows there: room (added)");
        MSBDCCAppleGrid full = { YES, 9, 10, 800.0, 84.0, 52.0, {1024.0, 768.0} };
        CHECK(!MSBDCCAppleGridRoom(full, &why) && [why containsString:@"scroll"], "Calculator: a full Control Center (it would scroll): no room, not added -- it waits in Settings > Control Center (%s)", why.UTF8String);
        MSBDCCAppleGrid pushes = free1; pushes.othersStay = NO;
        CHECK(!MSBDCCAppleGridRoom(pushes, &why), "Calculator: it would move another control: no room");
        MSBDCCBSCGrid bscFree = { 9, 4, 835.0, 85.0, 888.0 }, bscFull = { 12, 4, 835.0, 85.0, 888.0 };
        CHECK(MSBDCCBSCGridRoom(bscFree, &why) && !MSBDCCBSCGridRoom(bscFull, &why), "Calculator in BigSurCenter: the last row's free place: room; a full last row past the limit: no room");
        // removal: the Calculator's marker goes where the removal takes it out of Control Center; the user's own removal stays
        NSDictionary *ccWith = @{@"module-identifiers": [ipad17 arrayByAddingObject:calc], @"disabled-module-identifiers": @[]};
        NSDictionary *ccUserOut = @{@"module-identifiers": ipad17, @"disabled-module-identifiers": @[calc]};
        CHECK(MSBDCCAutoAddForgetOnRemovalOf(calc, @"added", @[ccWith], nil), "Calculator \"added\", in the list at the removal: the marker goes (a reinstall adds it again where there is room)");
        CHECK(!MSBDCCAutoAddForgetOnRemovalOf(calc, @"added", @[ccUserOut], nil) && !MSBDCCAutoAddForgetOnRemovalOf(calc, @"removed", @[ccWith], nil), "Calculator taken out by the user: kept, never back");
        CHECK(!MSBDCCAutoAddForgetOnRemovalOf(calc, @"added", @[cc17], nil), "Calculator in no list: kept");
        CHECK(MSBDCCAutoAddForgetOnRemoval(@"there", @[cc17], nil) == MSBDCCAutoAddForgetOnRemovalOf(kMSBDCCModuleID, @"there", @[cc17], nil), "RAM & CPU's forget is the same rule");
        CHECK(MSBDCCAutoAddLayoutHasModule(a12z, kMSBDCCSSHModuleID, 0) && !MSBDCCAutoAddLayoutHasModule(a12z, calc, 0) && !MSBDCCAutoAddLayoutHasModule(a12z, nil, 0), "18's layout: a module found by its identifier; none of the Calculator (18 never has ours)");
        // the order at a close: RAM & CPU first
        CHECK(MSBDCCAutoAddCalcDecidesNow(YES, NO, NO), "only the Calculator is due: it decides at the close");
        CHECK(MSBDCCAutoAddCalcDecidesNow(YES, YES, NO), "RAM & CPU looked and added nothing (there, removed, no room): the Calculator decides at the same close");
        CHECK(!MSBDCCAutoAddCalcDecidesNow(YES, YES, YES), "RAM & CPU was just added: the Calculator waits for the next presentation, measured with it");
        CHECK(!MSBDCCAutoAddCalcDecidesNow(NO, NO, NO), "the Calculator not due: nothing");

        printf("test-ccautoadd: %d passed, %d failed\n", passes, fails);
    }
    return fails ? 1 : 0;
}
