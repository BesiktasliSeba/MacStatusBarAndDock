#!/bin/bash
# test-displaypagegone.sh: the page of a display in Settings closes when that display is unplugged, on iPadOS 15 to 18 (tools/test-displaypagegone.m:
# msb_follow as written, on navigation stacks of both shapes). Then the code before the fix, which must fail. DPG_M: test another copy of the page.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M=${DPG_M:-../statusbar/macstatusbarprefs/MSBDisplaysController.m}
run() {   # run <MSBDisplaysController.m> <dir>
  mkdir -p "$2"
  awk '/^@implementation MSBDisplaysController/{f=1} f && /^- \(void\)msb_follow \{/{p=1} p{print} p && /^}/{exit}' "$1" > "$2/displaypagegone.inc"
  [ -s "$2/displaypagegone.inc" ] || { echo "FAIL  msb_follow is in MSBDisplaysController"; return 2; }
  clang -O0 -fobjc-arc -Wall -Werror -Wno-unused-function -I"$2" -I../statusbar/macstatusbarprefs -framework Foundation -o "$2/t" test-displaypagegone.m || return 3
  "$2/t"
}
run "$M" "$W/now"; rc=$?
[ $rc = 0 ] || exit 1
[ -n "$DPG_M" ] && exit 0
# made to fail: the page itself looked for in the stack, as up to 1.9.2 (never there on 18)
sed 's/nav ? MSBSSEntryOf(self, nav) : nil/nav ? self : nil/' "$M" > "$W/old.m"
cmp -s "$M" "$W/old.m" && { echo "FAIL  the copy before the fix is the same file"; exit 1; }
run "$W/old.m" "$W/old" > "$W/old.out" 2>&1; rc=$?
if [ $rc = 1 ] && [ "$(grep -c '^FAIL  18 (.*unplugged: the page closes, once' "$W/old.out")" = 2 ] && ! grep -q '^FAIL  15-17' "$W/old.out"; then
  echo "PASS  made to fail: without the fix the page stays on 18 (both shapes) and still closes on 15 to 17"
else echo "FAIL  made to fail: without the fix"; cat "$W/old.out"; exit 1; fi
# Settings' list hears that the last display is gone (StatusBarSettingsRow.x DisplaysFollow, the real function): the page beside the list has to give way
# whether the row is still in the list or went with an earlier rebuild of it.
L=../statusbar/macstatusbarsettings/StatusBarSettingsRow.x
cat > "$W/follow.m" <<'C'
#import <Foundation/Foundation.h>
#include "../common/DisplayPresent.h"
@interface PSListController : NSObject
@end
@implementation PSListController
- (NSArray *)specifiers { return @[]; }
@end
static PSListController *gRowList; static BOOL gShown; static uint64_t gWord; static int gBack, gRow; static NSString *const kDisplaysRowID = @"d";
static BOOL MSBDG18Root(void) { return NO; }
static void MSBDSidebar18Reload(void) {}
static BOOL MSBDSidebar18Active(void) { return NO; }
static void InsertRow18(id l) {}
static NSArray *MSBDMLIdentifiers(id l, NSArray *s) { return s; }
static NSInteger MSBDMLIndexOf(NSArray *a, NSString *k, BOOL x) { return gShown ? 3 : NSNotFound; }
static void SBRowLog(NSString *s) {}
static void DisplaysRowKeepScroll(id l) { gRow++; gShown = MSBDDisplayRowWanted(gWord); }
static void DisplaysPageBack(void) { gBack++; }
#define MSBDDisplayWord() gWord
#define MSBDDisplayThere() MSBDDisplayRowWanted(gWord)
#include "follow.inc"
static int bad; static void Row(BOOL shown, uint64_t word, int row, int back, const char *what) { gShown = shown; gWord = word; gRow = gBack = 0; DisplaysFollow(); BOOL ok = gRow == row && gBack == back; bad += !ok; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
int main(void) { gRowList = [PSListController new];
  Row(YES, 0, 1, 1, "the last display goes: the row goes, and the page is asked to give way");
  Row(NO, 0, 0, 1, "  ... the row went before (the list was built again first): the page is asked all the same");
  Row(YES, 1, 0, 0, "a display is there, the row too: nothing");
  Row(NO, 1, 1, 0, "a display comes: the row comes, no page is asked"); return bad; }
C
follow() { mkdir -p "$W/$2"; awk '/^static void DisplaysFollow\(void\) \{/{f=1} f{print} f&&/^}/{exit}' "$1" > "$W/$2/follow.inc"; clang -fobjc-arc -Wall -Werror -Wno-unused-function -I"$W/$2" -I../common -I. -framework Foundation -o "$W/$2/f" "$W/follow.m" || return 9; "$W/$2/f"; }
follow "$L" f1 || exit 1
sed 's/^    if (!MSBDDisplayThere()) DisplaysPageBack();.*$/    if (change < 0) DisplaysPageBack();/' "$L" > "$W/L.x"; cmp -s "$L" "$W/L.x" && { echo "FAIL  the copy before the fix is the same file"; exit 1; }
follow "$W/L.x" f2 > "$W/f2.out"; [ $? = 1 ] && grep -q '^FAIL    ... the row went before' "$W/f2.out" && echo "PASS  made to fail: asked only when the row goes at that moment" || { echo "FAIL  made to fail: asked only when the row goes"; cat "$W/f2.out"; exit 1; }
# ... and the page gives way (DisplaysPageBack, the real function): first a question it asked is closed, whether Settings has one column or two.
cat > "$W/back.m" <<'C'
#import <Foundation/Foundation.h>
#include <stdio.h>
typedef CGFloat TF; typedef enum { UITableViewScrollPositionNone } TP;
static NSMutableArray *gDid;
@class UINavigationController, UISplitViewController;
@interface UIViewController : NSObject
@property (nonatomic, strong) UIViewController *presentedViewController; @property (nonatomic, strong) UINavigationController *navigationController; @property (nonatomic, strong) UISplitViewController *splitViewController;
- (void)dismissViewControllerAnimated:(BOOL)a completion:(id)c;
@end
@implementation UIViewController
- (void)dismissViewControllerAnimated:(BOOL)a completion:(id)c { [gDid addObject:@"question closed"]; self.presentedViewController = nil; }
@end
@interface UIAlertController : UIViewController
@end
@implementation UIAlertController
@end
@interface UINavigationController : UIViewController
@property (nonatomic, strong) NSArray *viewControllers;
- (void)popToViewController:(id)c animated:(BOOL)a;
@end
@implementation UINavigationController
- (void)popToViewController:(id)c animated:(BOOL)a { [gDid addObject:@"back to the list"]; }
@end
@interface UISplitViewController : UIViewController
@property (nonatomic) BOOL isCollapsed;
@end
@implementation UISplitViewController
@end
@interface UITableView : NSObject
- (void)selectRowAtIndexPath:(id)p animated:(BOOL)a scrollPosition:(TP)s;
@end
@implementation UITableView
- (void)selectRowAtIndexPath:(id)p animated:(BOOL)a scrollPosition:(TP)s {}
@end
@interface PSSpecifier : NSObject
@end
@implementation PSSpecifier
@end
@interface PSListController : UIViewController
@property (nonatomic, strong) UITableView *table;
- (NSArray *)specifiers; - (NSIndexPath *)indexPathForSpecifier:(id)s; - (void)tableView:(id)t didSelectRowAtIndexPath:(id)p;
@end
@implementation PSListController
- (NSArray *)specifiers { return @[]; }
- (NSIndexPath *)indexPathForSpecifier:(id)s { return [NSIndexPath indexPathWithIndex:1]; }
- (void)tableView:(id)t didSelectRowAtIndexPath:(id)p { [gDid addObject:@"General"]; }
@end
@interface TPage : UIViewController
@property (nonatomic) BOOL msb_seenThere;
@end
@implementation TPage
@end
static PSListController *gRowList; static TPage *gPage; static BOOL gThere;
static BOOL MSBDDisplayThere(void) { return gThere; }
static Class DisplaysPage(void) { return [TPage class]; }
static UIViewController *FindController(id in, Class c) { return gPage; }
static PSSpecifier *MSBDMLRowFor(id l, NSArray *s, NSString *n, BOOL x) { return [PSSpecifier new]; }
static void SBRowLog(NSString *s) {}
#include "back.inc"
static int bad; static void Row(BOOL one, UIViewController *over, BOOL first, NSString *want, const char *what) {
  gDid = [NSMutableArray array]; gRowList = [PSListController new]; gRowList.table = [UITableView new]; gRowList.splitViewController = [UISplitViewController new]; gRowList.splitViewController.isCollapsed = one;
  gPage = [TPage new]; gPage.msb_seenThere = YES; UINavigationController *own = [UINavigationController new], *its = [UINavigationController new]; own.viewControllers = @[gRowList]; gRowList.navigationController = own;
  its.viewControllers = first ? @[gPage] : @[[UIViewController new], gPage]; its.presentedViewController = over; gPage.navigationController = its; DisplaysPageBack();
  NSString *did = [gDid componentsJoinedByString:@", "]; BOOL ok = [did isEqualToString:want]; bad += !ok; printf("%s  %s%s%s\n", ok ? "PASS" : "FAIL", what, ok ? "" : ": ", ok ? "" : did.UTF8String); }
int main(void) {
  Row(YES, nil, YES, @"back to the list", "one column: back to the list");
  Row(YES, [UIAlertController new], YES, @"question closed, back to the list", "  ... with a question open: that is closed first");
  Row(NO, nil, YES, @"General", "two columns: General takes its place");
  Row(NO, [UIAlertController new], YES, @"question closed, General", "  ... with a question open: that is closed first");
  Row(YES, [UIViewController new], YES, @"back to the list", "anything else over it is not ours: left alone");
  Row(YES, [UIAlertController new], NO, @"", "another page below it: the page does it all itself");
  gThere = YES; Row(YES, [UIAlertController new], YES, @"", "a display is there: nothing"); return bad; }
C
back() { mkdir -p "$W/$2"; awk '/^static void DisplaysPageBack\(void\) \{/{f=1} f{print} f&&/^}/{exit}' "$1" > "$W/$2/back.inc"; clang -fobjc-arc -Wall -Werror -Wno-unused-function -I"$W/$2" -framework Foundation -o "$W/$2/b" "$W/back.m" || return 9; "$W/$2/b"; }
back "$L" b1 || exit 1
sed '/isKindOfClass:\[UIAlertController class\]\]) \[page.navigationController dismiss/d' "$L" > "$W/M.x"; cmp -s "$L" "$W/M.x" && { echo "FAIL  the copy before the fix is the same file"; exit 1; }
back "$W/M.x" b2 > "$W/b2.out"; [ $? = 2 ] && echo "PASS  made to fail: the question left standing over Settings" || { echo "FAIL  made to fail: the question left standing"; cat "$W/b2.out"; exit 1; }
echo "ALL PASS"
