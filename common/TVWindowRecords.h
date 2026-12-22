// TVWindowRecords.h -- how the windows of the iPadOS 15 desktop on an external display stand: one list, back to front, that everything which takes
// them down and puts them back uses (statusbar/Ext15Records.h) -- a new resolution or desktop size, the display unplugged and connected again, a
// respring. One entry for a window: its app, its frame in fractions of the desktop with the desktop's width in points at that time, whether it was in
// the Dock, whether it filled the display by its green button, whether it was the active one, and which of the display's desktops it was on.
// Foundation only, so the Mac test (tools/test-ext15records.sh) runs this very code.
#ifndef MSBD_TV_WINDOW_RECORDS_H
#define MSBD_TV_WINDOW_RECORDS_H
#import <Foundation/Foundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

#define MSBD_TV_OPEN_KEY "ext15Open"   // (com.besiktasliseba.macstatusbar: the list a respring finds; none while no window is there)
#define kMSBDTVRecordsMax 12

// frame: CGRectNull for a window with no frame of its own (an app that can only fill the display).
static inline NSDictionary *MSBDTVRecord(NSString *bundle, CGRect frame, int points, BOOL dock, BOOL full, BOOL active) {
    NSMutableDictionary *r = [NSMutableDictionary dictionaryWithObject:bundle forKey:@"bundle"];
    if (!CGRectIsNull(frame)) {
        NSMutableArray *f = [NSMutableArray array]; const double v[4] = { frame.origin.x, frame.origin.y, frame.size.width, frame.size.height };
        for (int i = 0; i < 4; i++) [f addObject:@(round(v[i] * 1e5) / 1e5)];   // (a hundredth of a pixel: the same place gives the same entry)
        r[@"frame"] = f; r[@"points"] = @(points);
    }
    if (dock) r[@"dock"] = @YES;
    if (full) r[@"full"] = @YES;
    if (active) r[@"active"] = @YES;
    return r;
}
static inline NSDictionary *MSBDTVRecordOnDesk(NSDictionary *r, int desk) {   // (the first desktop is not written)
    if (desk <= 0) return r;
    NSMutableDictionary *m = [r mutableCopy]; m[@"desk"] = @(desk); return m;
}
static inline int MSBDTVRecordDesk(NSDictionary *r) { id d = r[@"desk"]; return [d isKindOfClass:[NSNumber class]] && [d intValue] > 0 ? [d intValue] : 0; }
static inline CGRect MSBDTVRecordFrame(NSDictionary *r) {   // (null: none)
    NSArray *f = r[@"frame"];
    if (![f isKindOfClass:[NSArray class]] || f.count != 4) return CGRectNull;
    double v[4]; for (int i = 0; i < 4; i++) { if (![f[i] isKindOfClass:[NSNumber class]]) return CGRectNull; v[i] = [f[i] doubleValue]; if (!isfinite(v[i])) return CGRectNull; }
    return CGRectMake(v[0], v[1], v[2], v[3]);
}
// A window's places at the desktop's sizes, by the desktop's width in points: one that stood still since a size was chosen gets its old place at the old
// size. Worked out from the place between, what an edge had cut off there would stay cut off. known: the places so far; they count while the window is
// where the last of them put it (now, at the size was), else that place is the first of new ones.
static inline NSMutableDictionary<NSNumber *, NSDictionary *> *MSBDTVPlaces(NSDictionary<NSNumber *, NSDictionary *> *known, NSString *bundle, CGRect now, int was) {
    CGRect k = MSBDTVRecordFrame(known[@(was)]);
    BOOL stood = !CGRectIsNull(k) && fabs(k.origin.x - now.origin.x) < 0.001 && fabs(k.origin.y - now.origin.y) < 0.001 && fabs(k.size.width - now.size.width) < 0.001 && fabs(k.size.height - now.size.height) < 0.001;
    return stood ? [known mutableCopy] : [NSMutableDictionary dictionaryWithObject:MSBDTVRecord(bundle, now, was, NO, NO, NO) forKey:@(was)];
}
static inline NSDictionary *MSBDTVRecordOf(NSArray<NSDictionary *> *list, NSString *bundle) {
    for (NSDictionary *r in list) if ([r[@"bundle"] isEqual:bundle]) return r;
    return nil;
}
// The windows still on their way back from an earlier rebuild stand behind the ones that are there now; one app once, one active window at most.
static inline NSArray<NSDictionary *> *MSBDTVRecordsMerge(NSArray<NSDictionary *> *earlier, NSArray<NSDictionary *> *now) {
    BOOL active = NO; NSMutableArray *list = [NSMutableArray array];
    for (NSDictionary *r in now) if (r[@"active"]) active = YES;
    for (NSDictionary *r in earlier) {
        if (MSBDTVRecordOf(now, r[@"bundle"]) || MSBDTVRecordOf(list, r[@"bundle"])) continue;
        NSMutableDictionary *m = [r mutableCopy]; if (active) [m removeObjectForKey:@"active"];
        [list addObject:m];
    }
    [list addObjectsFromArray:now ?: @[]];
    return list;
}
// The stored list as it can be used: what is no entry is left out, an app counts once, at most kMSBDTVRecordsMax (the ones in front).
static inline NSArray<NSDictionary *> *MSBDTVRecordsRead(id stored) {
    NSMutableArray *list = [NSMutableArray array]; BOOL active = NO;
    if (![stored isKindOfClass:[NSArray class]]) return list;
    for (id e in [(NSArray *)stored reverseObjectEnumerator]) {
        if (list.count >= kMSBDTVRecordsMax || ![e isKindOfClass:[NSDictionary class]]) continue;
        NSString *b = e[@"bundle"]; id n = e[@"points"];
        if (![b isKindOfClass:[NSString class]] || !b.length || b.length > 255 || MSBDTVRecordOf(list, b)) continue;
        BOOL (^on)(NSString *) = ^BOOL(NSString *k) { id v = e[k]; return [v isKindOfClass:[NSNumber class]] && [v boolValue]; };
        BOOL a = on(@"active") && !active; if (a) active = YES;
        [list insertObject:MSBDTVRecordOnDesk(MSBDTVRecord(b, MSBDTVRecordFrame(e), [n isKindOfClass:[NSNumber class]] ? [n intValue] : 0, on(@"dock"), on(@"full"), a), MSBDTVRecordDesk(e)) atIndex:0];
    }
    return list;
}
// Does a window go back to the display when it is connected again? The app still runs, and it is still about: it has a window on the iPad, is in front
// there, or waits for the unlock to be opened there. One that was closed or quit meanwhile stays closed. Right after the cable (a display that only let
// go for a moment) the iPad has not opened them yet: all that still run.
static inline BOOL MSBDTVRecordReturns(BOOL runs, BOOL iPadWindow, BOOL inFront, BOOL waits, BOOL quiet, double goneFor) {
    return runs && (iPadWindow || inFront || waits || quiet || goneFor < 10);
}
#endif
