#!/bin/bash
# test-changednotif.sh: Mac Lock Screen, Group Notifications by App: a notification that changes. Held back when it came and changed while the strip does not
# own the list, it has to be put into iPadOS's list, which never had it; else it is in no list although the record says so. The real three hooks of
# NCNotificationStructuredListViewController (macsettings/MacLockScreen.x) on a stand-in of the list that ignores a change to what it does not have.
# Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/message.h>
typedef NSObject UIViewController;
@interface List : NSObject { @public NSMutableArray *in; int inserts, changes; }
@end
static NSMutableSet<NSString *> *gNotifShownInSLVC; static NSMutableDictionary<NSString *, id> *gNotifHeldReqs; static BOOL gNotifInOwnSync, gOwns; static id gNotifStructuredVC;
@interface MLNotifModel : NSObject
@property (nonatomic, copy) NSString *selectedSection;
@end
@implementation MLNotifModel
- (BOOL)isRequestSuppressed:(NSString *)r sectionID:(NSString *)s requestTimestamp:(double)t now:(double)n { return NO; }
- (void)removeRequestID:(NSString *)r {}
@end
static MLNotifModel *gNotifModel;
static BOOL MLNotifFeatureEnabled(void) { return YES; }
static BOOL MLNotifRequestIsGroupable(id r, NSString **i, NSString **s) { if (i) *i = [r componentsSeparatedByString:@"/"][1]; if (s) *s = [r componentsSeparatedByString:@"/"][0]; return ![r hasPrefix:@"call"]; }
static double MLNotifRequestTimestamp(id r) { return 0; }
static void MLNotifIngestRequest(id r, BOOL in) { NSString *i, *s; MLNotifRequestIsGroupable(r, &i, &s); gNotifHeldReqs[i] = r; if (in) [gNotifShownInSLVC addObject:i]; }
static void MLNotifRefreshStrip(BOOL a) {} static void MLNotifRecheckListSoon(void) {}
static BOOL MLNotifCanOwnListForSection(NSString *s) { return gOwns; }
static void MLNotifCallSLVCRequest(id vc, SEL s, id r) { ((void (*)(id, SEL, id))objc_msgSend)(vc, s, r); }
static NSString *idOf(id r) { NSString *i; MLNotifRequestIsGroupable(r, &i, NULL); return i; }
@implementation List
- (void)origInsert:(id)r { inserts++; [in addObject:r]; }
- (void)origRemove:(id)r { for (id o in [in copy]) if ([idOf(o) isEqual:idOf(r)]) [in removeObject:o]; }
- (void)origModify:(id)r { changes++; for (NSUInteger i = 0; i < in.count; i++) if ([idOf(in[i]) isEqual:idOf(r)]) in[i] = r; }   // (not there: nothing)
#include "cut.inc"
@end
static List *l;
static void fresh(BOOL owns, NSString *sel) { l = [List new]; l->in = [NSMutableArray array]; gNotifShownInSLVC = [NSMutableSet set]; gNotifHeldReqs = [NSMutableDictionary dictionary]; gNotifModel = [MLNotifModel new]; gNotifModel.selectedSection = sel; gOwns = owns; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static BOOL honest(void) { NSMutableSet *s = [NSMutableSet set]; for (id r in l->in) [s addObject:idOf(r)]; return [s isEqual:gNotifShownInSLVC] && s.count == l->in.count; }   // (the record says what is in the list)
int main(void) { @autoreleasepool {
    fresh(YES, @"other"); [l insertNotificationRequest:@"app/1/a"]; ok("it comes while the strip owns the list, another app chosen: held back", !l->in.count && honest() && gNotifHeldReqs[@"1"]);
    [l modifyNotificationRequest:@"app/1/b"]; ok("changed while the strip owns the list: still held back, its new text kept", !l->in.count && honest() && [gNotifHeldReqs[@"1"] isEqual:@"app/1/b"]);
    gOwns = NO; [l modifyNotificationRequest:@"app/1/c"]; ok("changed while the strip does not own it: in iPadOS's list, once, with its new text", [l->in isEqual:@[@"app/1/c"]] && honest() && l->inserts == 1 && !gNotifInOwnSync);
    [l modifyNotificationRequest:@"app/1/d"]; ok("changed again: changed there, not put in twice", [l->in isEqual:@[@"app/1/d"]] && honest() && l->inserts == 1 && l->changes == 1);
    fresh(NO, nil); [l insertNotificationRequest:@"app/2/a"]; [l modifyNotificationRequest:@"app/2/b"]; ok("one that iPadOS's list has from the start is changed there", [l->in isEqual:@[@"app/2/b"]] && l->inserts == 1 && l->changes == 1);
    fresh(YES, @"app"); [l insertNotificationRequest:@"app/3/a"]; [l modifyNotificationRequest:@"app/3/b"]; ok("the chosen app's: changed there", [l->in isEqual:@[@"app/3/b"]] && l->inserts == 1);
    fresh(NO, nil); [l->in addObject:@"app/4/a"]; [l modifyNotificationRequest:@"app/4/b"]; ok("one from before the switch was turned on: changed there, not put in twice", [l->in isEqual:@[@"app/4/b"]] && !l->inserts && honest());
    fresh(YES, @"other"); [l modifyNotificationRequest:@"call/5/a"]; ok("one that is never grouped goes its own way", l->changes == 1 && !gNotifHeldReqs[@"5"]);
    return bad; } }
EOM
go() {   # $1: folder, $2: the source
  for m in insert remove modify; do awk -v s="- (void)${m}NotificationRequest:(id)req {" 'index($0, s) == 1 { on = 1 } on { print } on && /^}/ { exit }' "$2" \
    | sed "s/%orig;/[self orig$(echo $m | cut -c1 | tr a-z A-Z)$(echo $m | cut -c2-):req];/"; done > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-objc-method-access -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
S="$R/macsettings/MacLockScreen.x"; mkdir "$W/real"; go "$W/real" "$S" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$S" > "$d/S"; cmp -s "$S" "$d/S" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/S" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "always a change (up to 1.9.5.2)" 's/if \(held\) \{ gNotifInOwnSync/if (0) { gNotifInOwnSync/'
mtf "always put in" 's/if \(held\) \{ gNotifInOwnSync/if (1) { gNotifInOwnSync/'
mtf "put in where it was only never seen before" 's/held = !shown && gNotifHeldReqs\[reqID\] != nil;/held = !shown;/'
mtf "asked after the record was written" 's/(    )BOOL shown = (\[gNotifShownInSLVC containsObject:reqID\]), held = !shown && gNotifHeldReqs\[reqID\] != nil;[^\n]*\n(    MLNotifIngestRequest\(req, shown\);\n)/$1BOOL shown = $2;\n$3    BOOL held = !shown && gNotifHeldReqs[reqID] != nil;\n/'
fi
[ $bad = 0 ] && echo "PASS  test-changednotif" || echo "FAIL  test-changednotif"; exit $bad
