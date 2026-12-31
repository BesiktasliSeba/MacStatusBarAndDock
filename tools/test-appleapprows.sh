#!/bin/bash
# Mac test of macsettings/AppleAppRows.x (305, 1.9.0.1: the Status Bar page's Apple Apps switches on Apple's own pages), the file itself as built, run
# against stand-ins of Preferences' list pages (test-appleapprows.m), Substrate's MSHookMessageEx and the two headers of ours it imports; the
# preferences and notifications in memory (nothing of this Mac's own is read or written). 347 (17 Dec, the 344 review's 305 findings): a list
# handed out empty first or built anew within a second still gets our rows (F1); a page observed by key-value observing too (F4); the dyld
# callback's install sends nothing to a page's class (F5); Search Field in Settings stored as a number (F6); our rows only while MacStatusBar is on,
# read when the page opens and when it comes back (F6).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/macsettings" "$W/common" "$W/inc/UIKit"
# (the file as one Objective-C file: its %ctor a plain function -- not called, the test calls the dyld callback itself --, and the iPadOS version
#  it reads the test's own, so the Mac's version decides nothing)
sed -e 's/^%ctor {$/static void AARTestCtor(void) {/' \
    -e 's/^static long AAROS(void) { return (long)\[NSProcessInfo processInfo\].operatingSystemVersion.majorVersion; }$/static long AAROS(void) { return gAARTestOS; }/' \
    ../macsettings/AppleAppRows.x > "$W/macsettings/AppleAppRows.m"
for want in 'static void AARTestCtor(void) {' 'static long AAROS(void) { return gAARTestOS; }'; do
  grep -qF "$want" "$W/macsettings/AppleAppRows.m" || { echo "FAIL  macsettings/AppleAppRows.x as the test builds it: '$want' not made (the file changed: update the test)"; exit 1; }
done
cat > "$W/inc/UIKit/UIKit.h" <<'EOF'
#pragma once
#import <Foundation/Foundation.h>
@interface UIViewController : NSObject
@property (nonatomic, copy) NSString *title;
- (void)viewWillAppear:(BOOL)animated;
@end
EOF
cat > "$W/inc/substrate.h" <<'EOF'
#pragma once
#import <objc/runtime.h>
static inline void MSHookMessageEx(Class c, SEL sel, IMP hook, IMP *orig) {   // (as Substrate does it: the class's own method replaced, an inherited one overridden)
    Method m = class_getInstanceMethod(c, sel);
    if (!m) { if (orig) *orig = NULL; return; }
    IMP was = method_getImplementation(m);
    if (!class_addMethod(c, sel, hook, method_getTypeEncoding(m))) method_setImplementation(m, hook);
    if (orig) *orig = was;
}
EOF
cat > "$W/common/NativeEmbed.h" <<'EOF'
#pragma once
static inline BOOL MSNEIsEmbedded(id page) { return NO; }
EOF
cat > "$W/common/LineSwitch.h" <<'EOF'
#pragma once
extern BOOL gAARTestBarLine;
static BOOL MSBDLineEnabled(NSString *line) { return [line isEqualToString:@"MacStatusBar"] ? gAARTestBarLine : YES; }
static void MSBDNoteSwitch(NSString *domain, NSString *key, NSString *title, BOOL was, BOOL on) {}
EOF
cp ../common/IndexGuard.h ../common/CrashReports.h "$W/common/"   # (1.9.5: what the search's guard switched off, said in the Settings Search footer)
clang -fobjc-arc -include ../common/Texts.h -Wall -Wno-unused-function -framework Foundation -I "$W/inc" -I "$W" -o "$W/t" test-appleapprows.m
"$W/t"
