#!/bin/bash
# FEATURE: release-contracts
# test-verify-x-move.sh -- Positive controls and made-to-fail mutation suite for tools/verify-x-move.py (Wave 2 Step 0b).
set -u
cd "$(dirname "$0")" || exit 1
ulimit -c 0 2>/dev/null || true

VXM="$(pwd)/verify-x-move.py"
LOGOS="${THEOS:-$HOME/theos}/bin/logos.pl"
[ -f "$LOGOS" ] || { echo "FAIL  logos.pl not found at $LOGOS"; exit 1; }
CLANG_BIN=$(xcrun -f clang)

SDK=$(xcrun --show-sdk-path --sdk iphoneos 2>/dev/null || xcrun --show-sdk-path 2>/dev/null)
IS_IOS_SDK=0
case "$SDK" in *iPhoneOS*) IS_IOS_SDK=1 ;; esac

W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-vxm.XXXXXX")
trap 'rm -rf "$W"' EXIT
rc=0

pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; rc=1; }

# ---- Build external libsub_stub.dylib once (mirrors CydiaSubstrate.framework external symbols) ----
mkdir -p "$W/inc" "$W/sublib"
cat > "$W/inc/substrate.h" <<'EOF'
#pragma once
#include <objc/runtime.h>
void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *old);
void MSHookFunction(void *sym, void *rep, void **old);
EOF
cat > "$W/sublib/sub.c" <<'EOF'
#include <stdint.h>
#include <objc/runtime.h>
static volatile uintptr_t gSubSink = 0;
__attribute__((visibility("default"))) void MSHookMessageEx(Class c, SEL s, IMP imp, IMP *old) {
    gSubSink ^= (uintptr_t)c ^ (uintptr_t)sel_getName(s) ^ (uintptr_t)imp;
    if (old) *old = imp;
}
__attribute__((visibility("default"))) void MSHookFunction(void *sym, void *rep, void **old) {
    gSubSink ^= (uintptr_t)sym ^ (uintptr_t)rep;
    if (old) *old = sym;
}
EOF
SUB_FLAGS=(-arch arm64 -isysroot "$SDK" -dynamiclib)
[ "$IS_IOS_SDK" = "1" ] && SUB_FLAGS+=(-arch arm64e -miphoneos-version-min=15.0) || SUB_FLAGS+=(-mmacosx-version-min=12.0)
"$CLANG_BIN" "${SUB_FLAGS[@]}" "$W/sublib/sub.c" -lobjc -o "$W/sublib/libsub_stub.dylib" || { fail "build libsub_stub.dylib"; exit 1; }

# ---- 1. Build synthetic BEFORE tree (StatusBar.x + MSBDSystemUtilities.m + ChargeQuiet.x + MSBDDebugTriggers.x) ----
make_base_before() {
    local T=$1
    mkdir -p "$T/statusbar" "$T/common"
    cat > "$T/common/Shared.h" <<'EOF'
#pragma once
#import <Foundation/Foundation.h>
extern int gExternalTargetFunc(int x);
EOF

    cat > "$T/statusbar/Makefile" <<'EOF'
MacStatusBarCore_FILES = StatusBar.x MSBDSystemUtilities.m ChargeQuiet.x
ifneq ($(FINALPACKAGE),1)
MacStatusBarCore_FILES += MSBDDebugTriggers.x
endif
EOF

    cat > "$T/statusbar/MSBDCoreInternal.h" <<'EOF'
#pragma once
#import <Foundation/Foundation.h>
#include "../common/Shared.h"
#if DEBUG
#define DMTestFlag(p) 1
#else
#define DMTestFlag(p) 0
#endif
static inline BOOL MSBDCtorSkip(const char *s) { (void)s; return NO; }
void MSBDChargeQuietInit(void);
#if DEBUG
void MSBDDebugTriggersInitInCtor(void);
#else
static inline void MSBDDebugTriggersInitInCtor(void) {}
#endif
EOF

    cat > "$T/statusbar/MSBDSystemUtilities.m" <<'EOF'
#import "MSBDCoreInternal.h"
static volatile int gSpotOnce = 0;
__attribute__((visibility("default"))) int gExternalTargetFunc(int x) { return x + 10; }
__attribute__((constructor, used)) static void MSBDSpotlightFilesCtor(void) {
    gSpotOnce++;
}
EOF

    cat > "$T/statusbar/ChargeQuiet.x" <<'EOF'
#import "MSBDCoreInternal.h"
%group CQChime
%hook NSObject
- (void)cq_playChime {
    %orig;
}
%end
%end

%group CQWake
%hook NSObject
- (void)cq_wakeForSource:(int)src {
    %orig(src);
}
%end
%end

void MSBDChargeQuietInit(void) {
    %init(CQChime);
    %init(CQWake);
}
EOF

    cat > "$T/statusbar/MSBDDebugTriggers.x" <<'EOF'
#import "MSBDCoreInternal.h"
#if DEBUG
%group DMDebugHooks
%hook NSObject
+ (void)dbg_pulse {
    %orig;
}
%end
%end

%group KillTraceDebug
%hookf(int, gExternalTargetFunc, int x) {
    int r = %orig(x);
    return r + 1;
}
%end

void MSBDDebugTriggersInitInCtor(void) {
    %init(DMDebugHooks);
    %init(KillTraceDebug);
}
#endif
EOF

    cat > "$T/statusbar/StatusBar.x" <<'EOF'
#import "MSBDCoreInternal.h"

@interface FakeBarView : NSObject
- (instancetype)initWithTag:(int)tag;
- (int)computeHeight:(int)v;
- (void)layoutBarNow;
@end
@implementation FakeBarView
- (instancetype)initWithTag:(int)tag { (void)tag; return [super init]; }
- (int)computeHeight:(int)v { return v; }
- (void)layoutBarNow {}
@end

static volatile int gCoreOffset = 5;
__attribute__((noinline)) static int DMOldHelper(int x) { return x + gCoreOffset; }

%hook FakeBarView
- (void)layoutBarNow {
    %orig;
}
%new
- (void)dm_layoutLogo {
}
%end

%group BarReveal
%hook FakeBarView
- (instancetype)initWithTag:(int)tag {
    return %orig(tag);
}
- (int)computeHeight:(int)v {
    return %orig(v) + DMOldHelper(1);
}
- (void)dealloc {
    %orig;
}
+ (int)barDefaultHeight {
    return 24;
}
%new(i@:@)
- (int)dm_metricForKey:(id)key {
    (void)key;
    return 7;
}
%end
%end

%group OtherGroup
%hook FakeBarView
- (int)otherStep:(int)x {
    return %orig(x) + DMOldHelper(x);
}
%end
%end

static void DMOtherInit(void) {
    %init(OtherGroup);
}

%ctor {
    if (!MSBDCtorSkip("chargequiet")) MSBDChargeQuietInit();
    %init(FakeBarView = objc_getClass("FakeBarView"));
    %init(BarReveal);
    MSBDDebugTriggersInitInCtor();
    DMOtherInit();
}
EOF
}

# ---- 2. Build synthetic AFTER tree (mechanical Wave 2 extraction of BarReveal into MSBDMenuBar.x) ----
make_clean_move() {
    local T=$1
    make_base_before "$T"

    cat > "$T/statusbar/Makefile" <<'EOF'
MacStatusBarCore_FILES = StatusBar.x MSBDSystemUtilities.m MSBDMenuBar.x ChargeQuiet.x
ifneq ($(FINALPACKAGE),1)
MacStatusBarCore_FILES += MSBDDebugTriggers.x
endif
EOF

    cat >> "$T/statusbar/MSBDCoreInternal.h" <<'EOF'
int MSBDCoreOldHelper(int x);
void MSBDMenuBarRevealInit(void);
EOF

    cat > "$T/statusbar/MSBDMenuBar.x" <<'EOF'
#import "MSBDCoreInternal.h"

@interface FakeBarView : NSObject
- (instancetype)initWithTag:(int)tag;
- (int)computeHeight:(int)v;
- (void)layoutBarNow;
@end

%group BarReveal
%hook FakeBarView
- (instancetype)initWithTag:(int)tag {
    return %orig(tag);
}
- (int)computeHeight:(int)v {
    return %orig(v) + MSBDCoreOldHelper(1);
}
- (void)dealloc {
    %orig;
}
+ (int)barDefaultHeight {
    return 24;
}
%new(i@:@)
- (int)dm_metricForKey:(id)key {
    (void)key;
    return 7;
}
%end
%end

void MSBDMenuBarRevealInit(void) {
    %init(BarReveal);
}
EOF

    cat > "$T/statusbar/StatusBar.x" <<'EOF'
#import "MSBDCoreInternal.h"

@interface FakeBarView : NSObject
- (instancetype)initWithTag:(int)tag;
- (int)computeHeight:(int)v;
- (void)layoutBarNow;
@end
@implementation FakeBarView
- (instancetype)initWithTag:(int)tag { (void)tag; return [super init]; }
- (int)computeHeight:(int)v { return v; }
- (void)layoutBarNow {}
@end

static volatile int gCoreOffset = 5;
__attribute__((noinline)) static int DMOldHelper(int x) { return x + gCoreOffset; }
int MSBDCoreOldHelper(int x) { return DMOldHelper(x); }

%hook FakeBarView
- (void)layoutBarNow {
    %orig;
}
%new
- (void)dm_layoutLogo {
}
%end

%group OtherGroup
%hook FakeBarView
- (int)otherStep:(int)x {
    return %orig(x) + DMOldHelper(x);
}
%end
%end

static void DMOtherInit(void) {
    %init(OtherGroup);
}

%ctor {
    if (!MSBDCtorSkip("chargequiet")) MSBDChargeQuietInit();
    %init(FakeBarView = objc_getClass("FakeBarView"));
    MSBDMenuBarRevealInit();
    MSBDDebugTriggersInitInCtor();
    DMOtherInit();
}
EOF
}

compile_synthetic_tree() {
    local T=$1
    local SINGLE_ARCH=${2:-0}
    local REUSE_FROM=${3:-}
    local OUT_LOG="$T/build-rel.log"
    : > "$OUT_LOG"
    local units
    units=$(awk -F= '/^MacStatusBarCore_FILES *=/{print $2}' "$T/statusbar/Makefile")
    local archs=("arm64")
    if [ "$IS_IOS_SDK" = "1" ] && [ "$SINGLE_ARCH" = "0" ]; then
        archs=("arm64" "arm64e")
    fi
    mkdir -p "$T/build"
    local slice_dylibs=()
    for arch in "${archs[@]}"; do
        mkdir -p "$T/.theos/obj/$arch"
        local objs=()
        for u in $units; do
            local obj="$T/.theos/obj/$arch/$u.test.o"
            local tgt_flags=()
            if [ "$IS_IOS_SDK" = "1" ]; then
                tgt_flags=(-arch "$arch" -isysroot "$SDK" -miphoneos-version-min=15.0)
            else
                tgt_flags=(-arch "$arch" -isysroot "$SDK" -mmacosx-version-min=12.0)
            fi
            local log_src="$u"
            [[ "$u" == *.x ]] && log_src="$T/.theos/obj/$arch/$u.m"
            echo "$CLANG_BIN ${tgt_flags[*]} -fobjc-arc -fvisibility=hidden -Xclang -ftype-visibility=default -g -O1 -fno-inline -fno-optimize-sibling-calls -I$W/inc -I$T/statusbar -I$T/common -x objective-c -c $log_src -o $obj" >> "$OUT_LOG"
            if [ -n "$REUSE_FROM" ] && [ -f "$REUSE_FROM/statusbar/$u" ] && [ -f "$REUSE_FROM/.theos/obj/$arch/$u.test.o" ] && \
               cmp -s "$T/statusbar/$u" "$REUSE_FROM/statusbar/$u" && cmp -s "$T/statusbar/MSBDCoreInternal.h" "$REUSE_FROM/statusbar/MSBDCoreInternal.h"; then
                cp "$REUSE_FROM/.theos/obj/$arch/$u.test.o" "$obj"
                [[ "$u" == *.x ]] && [ -f "$REUSE_FROM/.theos/obj/$arch/$u.m" ] && cp "$REUSE_FROM/.theos/obj/$arch/$u.m" "$T/.theos/obj/$arch/$u.m"
                objs+=("$obj")
                continue
            fi
            local src_full
            if [[ "$u" == *.x ]]; then
                perl "$LOGOS" -c warnings=error -c generator=MobileSubstrate "$T/statusbar/$u" > "$T/.theos/obj/$arch/$u.m" || return 1
                src_full="$T/.theos/obj/$arch/$u.m"
            else
                src_full="$T/statusbar/$u"
            fi
            local cmd=("$CLANG_BIN" "${tgt_flags[@]}" -fobjc-arc -fvisibility=hidden -Xclang -ftype-visibility=default -g -O1 -fno-inline -fno-optimize-sibling-calls -I"$W/inc" -I"$T/statusbar" -I"$T/common" -x objective-c -c "$src_full" -o "$obj")
            "${cmd[@]}" || return 1
            objs+=("$obj")
        done
        local sdy="$T/.theos/obj/$arch/MacStatusBarCore.dylib"
        local lflags=(-arch "$arch" -isysroot "$SDK" -dynamiclib -framework Foundation -L"$W/sublib" -lsub_stub)
        [ "$IS_IOS_SDK" = "1" ] && lflags+=(-miphoneos-version-min=15.0) || lflags+=(-mmacosx-version-min=12.0)
        "$CLANG_BIN" "${lflags[@]}" "${objs[@]}" -o "$sdy" || return 1
        xcrun dsymutil "$sdy" -o "$T/.theos/obj/$arch/MacStatusBarCore.dylib.dSYM" || return 1
        slice_dylibs+=("$sdy")
    done
    if [ "${#slice_dylibs[@]}" -gt 1 ]; then
        xcrun lipo -create "${slice_dylibs[@]}" -output "$T/build/MacStatusBarCore.dylib" || return 1
    else
        cp "${slice_dylibs[0]}" "$T/build/MacStatusBarCore.dylib" || return 1
    fi
}

ARCH_ARG="arm64"
[ "$IS_IOS_SDK" = "1" ] && ARCH_ARG="arm64,arm64e"

echo "-- 1. Synthetic baseline + clean mechanical Wave 2 move (all 8 checks) --"
B="$W/before"
A="$W/after-clean"
make_base_before "$B"
make_clean_move "$A"
compile_synthetic_tree "$B" || { fail "compile synthetic before tree"; exit 1; }
compile_synthetic_tree "$A" || { fail "compile synthetic clean after tree"; exit 1; }

if python3 -I -B "$VXM" \
    --before-tree "$B" --after-tree "$B" \
    --before-dylib "$B/build/MacStatusBarCore.dylib" --before-dsym-dir "$B/.theos/obj" \
    --after-dylib "$B/build/MacStatusBarCore.dylib" --after-dsym-dir "$B/.theos/obj" \
    --objdir "$B/.theos/obj" --makefile "$B/statusbar/Makefile" \
    --cc-log "$B/build-rel.log" --units "MSBDSystemUtilities.m,ChargeQuiet.x" \
    --archs "$ARCH_ARG" --checks init,hooks,hook_bodies,order,statics,undef,hook_funcs,funcs \
    --out "$W/out-self" > "$W/self.log" 2>&1; then
    pass "positive control 1: synthetic tree against itself passes all 8 checks ($ARCH_ARG)"
else
    cat "$W/self.log"
    fail "positive control 1: synthetic tree against itself failed"
fi

if python3 -I -B "$VXM" \
    --before-tree "$B" --after-tree "$A" \
    --before-dylib "$B/build/MacStatusBarCore.dylib" --before-dsym-dir "$B/.theos/obj" \
    --after-dylib "$A/build/MacStatusBarCore.dylib" --after-dsym-dir "$A/.theos/obj" \
    --objdir "$A/.theos/obj" --makefile "$A/statusbar/Makefile" \
    --cc-log "$A/build-rel.log" --units "MSBDSystemUtilities.m,MSBDMenuBar.x,ChargeQuiet.x" \
    --archs "$ARCH_ARG" --checks init,hooks,hook_bodies,order,statics,undef,hook_funcs,funcs \
    --out "$W/out-clean" > "$W/clean.log" 2>&1; then
    pass "positive control 2: valid mechanical Wave 2 .x move passes all 8 checks ($ARCH_ARG)"
else
    cat "$W/clean.log"
    fail "positive control 2: valid mechanical Wave 2 .x move failed"
fi

echo "-- 2. Made-to-fail mutation copies on Wave 2 .x move (each must fail) --"
mtf_src() { # $1 label, $2 checks, $3 expected_fail_prefix, $4 mutator_fn
    local d="$W/mtf-$((++mk))"
    make_clean_move "$d"
    "$4" "$d"
    python3 -I -B "$VXM" --before-tree "$B" --after-tree "$d" --checks "$2" --out "$d/out" > "$d/vxm.log" 2>&1
    local st=$?
    if [ "$st" -eq 1 ] && ! grep -q "logos.pl failed" "$d/vxm.log" && grep -q "^$3: FAIL" "$d/vxm.log"; then
        pass "caught ($3): $1"
    else
        cat "$d/vxm.log"
        fail "not caught (st=$st, want $3: FAIL): $1"
    fi
}

mtf_bin() { # $1 label, $2 checks, $3 expected_fail_prefix, $4 mutator_fn
    local d="$W/mtf-$((++mk))"
    make_clean_move "$d"
    "$4" "$d"
    compile_synthetic_tree "$d" 1 "$A" || { fail "mutant failed to compile: $1"; return; }
    python3 -I -B "$VXM" \
        --before-tree "$B" --after-tree "$d" \
        --before-dylib "$B/build/MacStatusBarCore.dylib" --before-dsym-dir "$B/.theos/obj" \
        --after-dylib "$d/build/MacStatusBarCore.dylib" --after-dsym-dir "$d/.theos/obj" \
        --objdir "$d/.theos/obj" --makefile "$d/statusbar/Makefile" \
        --cc-log "$d/build-rel.log" --units "MSBDSystemUtilities.m,MSBDMenuBar.x,ChargeQuiet.x" \
        --archs "arm64" --checks "$2" --out "$d/out" > "$d/vxm.log" 2>&1
    local st=$?
    if [ "$st" -eq 1 ] && ! grep -q "logos.pl failed" "$d/vxm.log" && grep -q "^$3: FAIL" "$d/vxm.log"; then
        pass "caught ($3): $1"
    else
        cat "$d/vxm.log"
        fail "not caught (st=$st, want $3: FAIL): $1"
    fi
}

mk=0

mut_drop_hook() { perl -0777 -pi -e 's/\+ \(int\)barDefaultHeight \{\n    return 24;\n\}\n//' "$1/statusbar/MSBDMenuBar.x"; }
mtf_src "dropped a moved %hook method in MSBDMenuBar.x" "hooks,hook_bodies,order" "hooks" mut_drop_hook

mut_merge_group() { perl -0777 -pi -e 's/%group BarReveal/%group OtherGroup/' "$1/statusbar/MSBDMenuBar.x"; perl -pi -e 's/%init\(BarReveal\);/%init(OtherGroup);/' "$1/statusbar/MSBDMenuBar.x"; }
mtf_src "moved hook merged into another %group" "hooks,hook_bodies,order" "hooks" mut_merge_group

mut_new_explicit_type() { perl -pi -e 's/%new\(i\@:\@\)/%new(q@:@)/' "$1/statusbar/MSBDMenuBar.x"; }
mtf_src "changed explicit %new(types) encoding on moved method" "hooks,hook_bodies,order" "hooks" mut_new_explicit_type

mut_new_implicit_type() {
    perl -0777 -pi -e 's/%new\n- \(void\)dm_layoutLogo \{\n\}/%new\n- (id)dm_layoutLogo {\n    return nil;\n}/' "$1/statusbar/StatusBar.x"
}
mtf_src "changed implicit %new method return type (-void -> -id)" "hooks,hook_bodies,order" "hooks" mut_new_implicit_type

mut_swap_inits_helper() { perl -0777 -pi -e 's/%init\(CQChime\);\n    %init\(CQWake\);/%init(CQWake);\n    %init(CQChime);/' "$1/statusbar/ChargeQuiet.x"; }
mtf_src "swapped two %init lines inside an init helper" "hooks,hook_bodies,order" "order" mut_swap_inits_helper

mut_swap_ctor_calls() { perl -0777 -pi -e 's/MSBDMenuBarRevealInit\(\);\n    MSBDDebugTriggersInitInCtor\(\);\n    DMOtherInit\(\);/DMOtherInit();\n    MSBDDebugTriggersInitInCtor();\n    MSBDMenuBarRevealInit();/' "$1/statusbar/StatusBar.x"; }
mtf_src "swapped two module init calls inside %ctor" "hooks,hook_bodies,order" "order" mut_swap_ctor_calls

mut_swap_group_methods() {
    perl -0777 -pi -e 's/- \(int\)computeHeight:\(int\)v \{\n    return %orig\(v\) \+ MSBDCoreOldHelper\(1\);\n\}\n- \(void\)dealloc \{\n    %orig;\n\}/- (void)dealloc {\n    %orig;\n}\n- (int)computeHeight:(int)v {\n    return %orig(v) + MSBDCoreOldHelper(1);\n}/' "$1/statusbar/MSBDMenuBar.x"
}
mtf_src "reordered two hooked methods inside the same %group" "hooks,hook_bodies,order" "order" mut_swap_group_methods

# Review: ungrouped %hook in a brand-new .x unit with no %group and no %ctor -> logos.pl succeeds with 0 errors and emits a hidden constructor!
mut_ungrouped_hidden_ctor() {
    perl -pi -e 's/MSBDMenuBar\.x ChargeQuiet\.x/MSBDMenuBar.x MSBDExtra.x ChargeQuiet.x/' "$1/statusbar/Makefile"
    cat > "$1/statusbar/MSBDExtra.x" <<'EOF'
#import "MSBDCoreInternal.h"
@interface FakeBarView : NSObject
- (void)layoutBarNow;
@end
%hook FakeBarView
- (void)rogueUngroupedHook {
    %orig;
}
%end
EOF
}
mtf_src "ungrouped %hook in new .x creating hidden Logos constructor (source order check)" "order" "order" mut_ungrouped_hidden_ctor
mtf_bin "ungrouped %hook in new .x creating hidden Logos constructor (Mach-O init check)" "init" "init" mut_ungrouped_hidden_ctor

mut_second_ctor() {
    cat >> "$1/statusbar/MSBDMenuBar.x" <<'EOF'
%ctor {
    static volatile int sRogue = 1;
    sRogue++;
}
EOF
}
mtf_src "second %ctor in extracted .x unit (source order check)" "order" "order" mut_second_ctor
mtf_bin "second %ctor in extracted .x unit (Mach-O init check)" "init" "init" mut_second_ctor

mut_changed_body() { perl -pi -e 's/MSBDCoreOldHelper\(1\)/MSBDCoreOldHelper(2)/' "$1/statusbar/MSBDMenuBar.x"; }
mtf_src "altered hook body logic in moved .x (source hook_bodies check)" "hook_bodies" "hook_bodies" mut_changed_body
mtf_bin "altered hook body logic in moved .x (Mach-O disassembly hook_funcs check)" "hook_funcs" "hook_funcs" mut_changed_body

mut_dup_static() {
    echo 'static int gSplitBrainDupCounter = 1;' >> "$1/statusbar/MSBDCoreInternal.h"
    perl -pi -e 's/return DMOldHelper\(x\);/return DMOldHelper(x) + gSplitBrainDupCounter++;/' "$1/statusbar/StatusBar.x"
    perl -pi -e 's/return 7;/return 7 + gSplitBrainDupCounter++;/' "$1/statusbar/MSBDMenuBar.x"
}
mtf_bin "duplicated split-brain static variable across two .o units" "statics" "statics" mut_dup_static

mut_plus_load() {
    cat >> "$1/statusbar/MSBDMenuBar.x" <<'EOF'
@interface RogueLoadClass : NSObject
@end
@implementation RogueLoadClass
+ (void)load {}
@end
EOF
}
mtf_bin "+load method introduced in extracted unit" "init" "init" mut_plus_load

mut_undef_if() {
    perl -0777 -pi -e 's/#import "MSBDCoreInternal.h"/#import "MSBDCoreInternal.h"\n#if MSBD_TYPO_UNDEFINED_FLAG\n#endif/' "$1/statusbar/MSBDMenuBar.x"
}
mtf_bin "undefined macro in #if inside extracted .x unit (-Werror=undef)" "undef" "undef" mut_undef_if

echo "-- 2b. Ungrouped-wrap (M06/M04/M08/M07) positive control + made-to-fail checks --"
make_uw_before() {
    local T=$1
    make_base_before "$T"
    perl -0777 -pi -e 's/(%hook FakeBarView)/\@interface FakeCCWindow : NSObject\n- (int)ccHeight:(int)h;\n- (BOOL)allowsOverlay;\n\@end\n\@implementation FakeCCWindow\n- (int)ccHeight:(int)h { return h; }\n- (BOOL)allowsOverlay { return YES; }\n\@end\n\n%hook FakeCCWindow\n- (int)ccHeight:(int)h {\n    return %orig(h) + DMOldHelper(1);\n}\n- (BOOL)allowsOverlay {\n    return %orig;\n}\n%end\n\n$1/' "$T/statusbar/StatusBar.x"
}

make_uw_clean() {
    local T=$1
    make_uw_before "$T"
    cat > "$T/statusbar/Makefile" <<'EOF'
MacStatusBarCore_FILES = StatusBar.x MSBDSystemUtilities.m MSBDControlCenterToday.x ChargeQuiet.x
ifneq ($(FINALPACKAGE),1)
MacStatusBarCore_FILES += MSBDDebugTriggers.x
endif
EOF
    cat >> "$T/statusbar/MSBDCoreInternal.h" <<'EOF'
int MSBDCoreOldHelper(int x);
void MSBDControlCenterMainHooksInit(void);
EOF
    cat > "$T/statusbar/MSBDControlCenterToday.x" <<'EOF'
#import "MSBDCoreInternal.h"

@interface FakeCCWindow : NSObject
- (int)ccHeight:(int)h;
- (BOOL)allowsOverlay;
@end

%group MSBDControlCenterMain
%hook FakeCCWindow
- (int)ccHeight:(int)h {
    return %orig(h) + MSBDCoreOldHelper(1);
}
- (BOOL)allowsOverlay {
    return %orig;
}
%end
%end

void MSBDControlCenterMainHooksInit(void) {
    %init(MSBDControlCenterMain);
}
EOF
    perl -0777 -pi -e 's/%hook FakeCCWindow.*?%end\n\n//s' "$T/statusbar/StatusBar.x"
    perl -0777 -pi -e 's/(static int DMOldHelper\(int x\) \{ return x \+ gCoreOffset; \})/$1\nint MSBDCoreOldHelper(int x) { return DMOldHelper(x); }/' "$T/statusbar/StatusBar.x"
    perl -0777 -pi -e 's/(%init\(FakeBarView = objc_getClass\("FakeBarView"\)\);)/MSBDControlCenterMainHooksInit();\n    $1/' "$T/statusbar/StatusBar.x"
}

BUW="$W/uw-before"
AUW="$W/uw-after"
UW_ALLOW="$W/uw-allow.tsv"
printf 'ungrouped-wrap:MSBDControlCenterMain\twrap FakeCCWindow ungrouped hooks into MSBDControlCenterMain\n' > "$UW_ALLOW"
make_uw_before "$BUW"
make_uw_clean "$AUW"
compile_synthetic_tree "$BUW" || { fail "compile synthetic uw-before tree"; exit 1; }
compile_synthetic_tree "$AUW" || { fail "compile synthetic uw-after tree"; exit 1; }

if python3 -I -B "$VXM" \
    --before-tree "$BUW" --after-tree "$AUW" \
    --before-dylib "$BUW/build/MacStatusBarCore.dylib" --before-dsym-dir "$BUW/.theos/obj" \
    --after-dylib "$AUW/build/MacStatusBarCore.dylib" --after-dsym-dir "$AUW/.theos/obj" \
    --objdir "$AUW/.theos/obj" --makefile "$AUW/statusbar/Makefile" \
    --cc-log "$AUW/build-rel.log" --units "MSBDSystemUtilities.m,MSBDControlCenterToday.x,ChargeQuiet.x" \
    --allow "$UW_ALLOW" --archs "$ARCH_ARG" \
    --checks init,hooks,hook_bodies,order,statics,undef,hook_funcs,funcs \
    --out "$W/out-uw-clean" > "$W/uw-clean.log" 2>&1; then
    pass "positive control 3: ungrouped-wrap move passes all 8 checks ($ARCH_ARG)"
else
    cat "$W/uw-clean.log"
    fail "positive control 3: ungrouped-wrap move failed"
fi

# Positive UW1-rec: self-recursive %init helper (DMTryHookBigSurCenter) moved behind cross-TU MSBDCC_ trampoline passes order
UW_RB="$W/uw-rec-before"
UW_RA="$W/uw-rec-after"
make_uw_before "$UW_RB"
make_uw_clean "$UW_RA"
perl -0777 -pi -e 's/(%hook FakeBarView)/%group BSCHeightFix\n%hook FakeCCWindow\n- (int)bscAdjust:(int)h {\n    return %orig(h);\n}\n%end\n%end\nstatic void DMTryHookBigSurCenter(int attempt) {\n    if (attempt == 0) {\n        %init(BSCHeightFix);\n    } else if (attempt < 2) {\n        DMTryHookBigSurCenter(attempt + 1);\n    }\n}\n\n$1/' "$UW_RB/statusbar/StatusBar.x"
perl -0777 -pi -e 's/(DMOtherInit\(\);)/$1\n    DMTryHookBigSurCenter(0);/' "$UW_RB/statusbar/StatusBar.x"
cat >> "$UW_RA/statusbar/MSBDCoreInternal.h" <<'EOF'
void MSBDCC_DMTryHookBigSurCenter(int attempt);
#ifdef MSBD_CORE_MONOLITH_TU
#define DMTryHookBigSurCenter MSBDCC_DMTryHookBigSurCenter
#endif
EOF
cat >> "$UW_RA/statusbar/MSBDControlCenterToday.x" <<'EOF'
%group BSCHeightFix
%hook FakeCCWindow
- (int)bscAdjust:(int)h {
    return %orig(h);
}
%end
%end
static void DMTryHookBigSurCenter(int attempt) {
    if (attempt == 0) {
        %init(BSCHeightFix);
    } else if (attempt < 2) {
        DMTryHookBigSurCenter(attempt + 1);
    }
}
void MSBDCC_DMTryHookBigSurCenter(int attempt) { DMTryHookBigSurCenter(attempt); }
EOF
perl -0777 -pi -e 's/#import "MSBDCoreInternal.h"/#define MSBD_CORE_MONOLITH_TU 1\n#import "MSBDCoreInternal.h"/; s/(DMOtherInit\(\);)/$1\n    DMTryHookBigSurCenter(0);/' "$UW_RA/statusbar/StatusBar.x"
if python3 -I -B "$VXM" --before-tree "$UW_RB" --after-tree "$UW_RA" --allow "$UW_ALLOW" --checks hooks,hook_bodies,order --out "$UW_RA/out" > "$UW_RA/vxm.log" 2>&1; then
    pass "positive control 3b: self-recursive %init helper behind cross-TU trampoline passes hooks, hook_bodies, order"
else
    cat "$UW_RA/vxm.log"
    fail "positive control 3b: self-recursive %init helper failed"
fi

# Positive 3c + MTFs UW1f/UW1g: cross-TU *CoreImpl.h macro-aliased %init helper
# (module -> #define DMInitCoreLeaf MSBDCCCore_DMInitCoreLeaf in MSBDControlCenterCore.h -> CoreImpl.h -> StatusBar.x DMInitCoreLeaf -> %init(CoreLeafA), %init(CoreLeafB))
make_coreimpl_cycle_trees() {
    local TB=$1 TA=$2
    make_uw_before "$TB"
    make_uw_clean "$TA"
    perl -0777 -pi -e 's/(%hook FakeBarView)/%group CoreLeafA\n%hook FakeBarView\n- (int)coreLeafA:(int)v {\n    return %orig(v);\n}\n%end\n%end\n%group CoreLeafB\n%hook FakeBarView\n- (int)coreLeafB:(int)v {\n    return %orig(v);\n}\n%end\n%end\nstatic void DMInitCoreLeaf(void) {\n    %init(CoreLeafA);\n    %init(CoreLeafB);\n}\nstatic void DMModInit(void) {\n    DMInitCoreLeaf();\n}\n\n$1/' "$TB/statusbar/StatusBar.x"
    perl -0777 -pi -e 's/(DMOtherInit\(\);)/$1\n    DMModInit();/' "$TB/statusbar/StatusBar.x"
    perl -0777 -pi -e 's/(%hook FakeBarView)/%group CoreLeafA\n%hook FakeBarView\n- (int)coreLeafA:(int)v {\n    return %orig(v);\n}\n%end\n%end\n%group CoreLeafB\n%hook FakeBarView\n- (int)coreLeafB:(int)v {\n    return %orig(v);\n}\n%end\n%end\nstatic void DMInitCoreLeaf(void) {\n    %init(CoreLeafA);\n    %init(CoreLeafB);\n}\n\n$1/' "$TA/statusbar/StatusBar.x"
    cat > "$TA/statusbar/MSBDControlCenterToday.h" <<'EOF'
#pragma once
void MSBDCC_DMModInit(void);
void MSBDCCCore_DMInitCoreLeaf(void);
#define DMModInit MSBDCC_DMModInit
EOF
    cat > "$TA/statusbar/MSBDControlCenterCore.h" <<'EOF'
#pragma once
void MSBDCCCore_DMInitCoreLeaf(void);
#define DMInitCoreLeaf MSBDCCCore_DMInitCoreLeaf
EOF
    cat > "$TA/statusbar/MSBDControlCenterCoreImpl.h" <<'EOF'
#pragma once
#import "MSBDControlCenterToday.h"
void MSBDCCCore_DMInitCoreLeaf(void) { DMInitCoreLeaf(); }
EOF
    perl -0777 -pi -e 's/#import "MSBDCoreInternal.h"/#import "MSBDCoreInternal.h"\n#import "MSBDControlCenterToday.h"/; s/(DMOtherInit\(\);)/$1\n    DMModInit();/' "$TA/statusbar/StatusBar.x"
    echo '#include "MSBDControlCenterCoreImpl.h"' >> "$TA/statusbar/StatusBar.x"
    perl -0777 -pi -e 's/#import "MSBDCoreInternal.h"/#import "MSBDCoreInternal.h"\n#import "MSBDControlCenterCore.h"/' "$TA/statusbar/MSBDControlCenterToday.x"
    cat >> "$TA/statusbar/MSBDControlCenterToday.x" <<'EOF'
static void DMModInit(void) {
    DMInitCoreLeaf();
}
void MSBDCC_DMModInit(void) { DMModInit(); }
EOF
}

UW_CB="$W/uw-coreimpl-before"
UW_CA="$W/uw-coreimpl-after"
make_coreimpl_cycle_trees "$UW_CB" "$UW_CA"
if python3 -I -B "$VXM" --before-tree "$UW_CB" --after-tree "$UW_CA" --allow "$UW_ALLOW" --checks hooks,hook_bodies,order --out "$UW_CA/out" > "$UW_CA/vxm.log" 2>&1; then
    pass "positive control 3c: cross-TU *CoreImpl.h macro-aliased %init helper resolves without cycle drop"
else
    cat "$UW_CA/vxm.log"
    fail "positive control 3c: cross-TU *CoreImpl.h macro-aliased %init helper failed"
fi

# Made-to-fail UW1f (verify-x-move.py resolve_fn): real core %init order swapped behind *CoreImpl.h trampoline
UW_CF_B="$W/uw-mtf-coreimpl-swap-before"
UW_CF_A="$W/uw-mtf-coreimpl-swap-after"
make_coreimpl_cycle_trees "$UW_CF_B" "$UW_CF_A"
perl -0777 -pi -e 's/%init\(CoreLeafA\);\n    %init\(CoreLeafB\);/%init(CoreLeafB);\n    %init(CoreLeafA);/' "$UW_CF_A/statusbar/StatusBar.x"
if ! python3 -I -B "$VXM" --before-tree "$UW_CF_B" --after-tree "$UW_CF_A" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_CF_A/out" > "$UW_CF_A/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_CF_A/vxm.log" && grep -q "^hooks: PASS" "$UW_CF_A/vxm.log" && grep -q "^order: FAIL" "$UW_CF_A/vxm.log"; then
    pass "caught (order): swapped %init(CoreLeafA/B) behind cross-TU *CoreImpl.h trampoline"
else
    cat "$UW_CF_A/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): swapped %init behind *CoreImpl.h trampoline"
fi

# Made-to-fail UW1g (verify-x-move.py resolve_fn): *CoreImpl.h trampoline self-recurses instead of forwarding to real DMInitCoreLeaf
UW_CG_B="$W/uw-mtf-coreimpl-self-before"
UW_CG_A="$W/uw-mtf-coreimpl-self-after"
make_coreimpl_cycle_trees "$UW_CG_B" "$UW_CG_A"
perl -0777 -pi -e 's/void MSBDCCCore_DMInitCoreLeaf\(void\) \{ DMInitCoreLeaf\(\); \}/void MSBDCCCore_DMInitCoreLeaf(void) { MSBDCCCore_DMInitCoreLeaf(); }/' "$UW_CG_A/statusbar/MSBDControlCenterCoreImpl.h"
if ! python3 -I -B "$VXM" --before-tree "$UW_CG_B" --after-tree "$UW_CG_A" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_CG_A/out" > "$UW_CG_A/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_CG_A/vxm.log" && grep -q "^hooks: PASS" "$UW_CG_A/vxm.log" && grep -q "^order: FAIL" "$UW_CG_A/vxm.log"; then
    pass "caught (order): self-recursing *CoreImpl.h trampoline fails to reach core %init(CoreLeafA/B)"
else
    cat "$UW_CG_A/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): self-recursing *CoreImpl.h trampoline"
fi

# Made-to-fail UW1a (verify-x-move.py check_order_mode): wrapped group init moved out of mainhooks order
UW_M1="$W/uw-mtf-order-pos"
make_uw_clean "$UW_M1"
perl -0777 -pi -e 's/MSBDControlCenterMainHooksInit\(\);\n    (%init\(FakeBarView = objc_getClass\("FakeBarView"\)\);)/$1/; s/DMOtherInit\(\);/DMOtherInit();\n    MSBDControlCenterMainHooksInit();/' "$UW_M1/statusbar/StatusBar.x"
if ! python3 -I -B "$VXM" --before-tree "$BUW" --after-tree "$UW_M1" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_M1/out" > "$UW_M1/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_M1/vxm.log" && grep -q "^hooks: PASS" "$UW_M1/vxm.log" && grep -q "^order: FAIL" "$UW_M1/vxm.log"; then
    pass "caught (order): ungrouped-wrap init moved out of %ctor mainhooks position"
else
    cat "$UW_M1/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): ungrouped-wrap init out of %ctor order"
fi

# Made-to-fail UW1b (verify-x-move.py check_order_mode): wrapped group never %init-ed in %ctor while host still has _ungrouped
UW_M2="$W/uw-mtf-order-missing-init"
make_uw_clean "$UW_M2"
perl -0777 -pi -e 's/MSBDControlCenterMainHooksInit\(\);\n    //' "$UW_M2/statusbar/StatusBar.x"
if ! python3 -I -B "$VXM" --before-tree "$BUW" --after-tree "$UW_M2" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_M2/out" > "$UW_M2/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_M2/vxm.log" && grep -q "^hooks: PASS" "$UW_M2/vxm.log" && grep -q "^order: FAIL" "$UW_M2/vxm.log"; then
    pass "caught (order): ungrouped-wrap group omitted from %ctor"
else
    cat "$UW_M2/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): ungrouped-wrap group omitted from %ctor"
fi

# Made-to-fail UW1c (verify-x-move.py check_order_mode): reordered methods inside wrapped ungrouped %group
UW_M3="$W/uw-mtf-order-intra"
make_uw_clean "$UW_M3"
perl -0777 -pi -e 's/- \(int\)ccHeight:\(int\)h \{\n    return %orig\(h\) \+ MSBDCoreOldHelper\(1\);\n\}\n- \(BOOL\)allowsOverlay \{\n    return %orig;\n\}/- (BOOL)allowsOverlay {\n    return %orig;\n}\n- (int)ccHeight:(int)h {\n    return %orig(h) + MSBDCoreOldHelper(1);\n}/' "$UW_M3/statusbar/MSBDControlCenterToday.x"
if ! python3 -I -B "$VXM" --before-tree "$BUW" --after-tree "$UW_M3" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_M3/out" > "$UW_M3/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_M3/vxm.log" && grep -q "^hooks: PASS" "$UW_M3/vxm.log" && grep -q "^order: FAIL" "$UW_M3/vxm.log"; then
    pass "caught (order): reordered hooked methods inside ungrouped-wrap %group"
else
    cat "$UW_M3/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): reordered hooked methods inside ungrouped-wrap %group"
fi

# Made-to-fail UW1d (verify-x-move.py check_order_mode): duplicate consecutive wrapped-group %init inside %ctor
UW_M3D="$W/uw-mtf-order-dup-init"
make_uw_clean "$UW_M3D"
perl -0777 -pi -e 's/MSBDControlCenterMainHooksInit\(\);/MSBDControlCenterMainHooksInit();\n    MSBDControlCenterMainHooksInit();/' "$UW_M3D/statusbar/StatusBar.x"
if ! python3 -I -B "$VXM" --before-tree "$BUW" --after-tree "$UW_M3D" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_M3D/out" > "$UW_M3D/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_M3D/vxm.log" && grep -q "^hooks: PASS" "$UW_M3D/vxm.log" && grep -q "^order: FAIL" "$UW_M3D/vxm.log"; then
    pass "caught (order): duplicate consecutive ungrouped-wrap %init in %ctor"
else
    cat "$UW_M3D/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): duplicate consecutive ungrouped-wrap %init in %ctor"
fi

# Made-to-fail UW1e (verify-x-move.py check_order_mode): wrapped-group init placed outside !DMCtorSkip("mainhooks") guard
UW_M3E_B="$W/uw-mtf-guard-before"
UW_M3E_A="$W/uw-mtf-guard-after"
make_uw_before "$UW_M3E_B"
make_uw_clean "$UW_M3E_A"
perl -0777 -pi -e 's/(%init\(FakeBarView = objc_getClass\("FakeBarView"\)\);)/if (!MSBDCtorSkip("mainhooks")) $1/' "$UW_M3E_B/statusbar/StatusBar.x"
perl -0777 -pi -e 's/MSBDControlCenterMainHooksInit\(\);\n    (%init\(FakeBarView = objc_getClass\("FakeBarView"\)\);)/MSBDControlCenterMainHooksInit();\n    if (!MSBDCtorSkip("mainhooks")) { $1 }/' "$UW_M3E_A/statusbar/StatusBar.x"
if ! python3 -I -B "$VXM" --before-tree "$UW_M3E_B" --after-tree "$UW_M3E_A" --allow "$UW_ALLOW" --checks hooks,order --out "$UW_M3E_A/out" > "$UW_M3E_A/vxm.log" 2>&1 && \
   ! grep -q "logos.pl failed" "$UW_M3E_A/vxm.log" && grep -q "^hooks: PASS" "$UW_M3E_A/vxm.log" && grep -q "^order: FAIL" "$UW_M3E_A/vxm.log"; then
    pass "caught (order): ungrouped-wrap init placed outside !MSBDCtorSkip(\"mainhooks\") guard"
else
    cat "$UW_M3E_A/vxm.log"
    fail "not caught (want hooks: PASS + order: FAIL): ungrouped-wrap init placed outside mainhooks guard"
fi

# Made-to-fail UW2a (verify-x-equiv.py run_funcs_compare): altered instruction inside paired $_ungrouped$ -> $NewGroup$ hook in Mach-O
UW_M4="$W/uw-mtf-hookfuncs-body"
make_uw_clean "$UW_M4"
perl -pi -e 's/MSBDCoreOldHelper\(1\)/MSBDCoreOldHelper(2)/' "$UW_M4/statusbar/MSBDControlCenterToday.x"
compile_synthetic_tree "$UW_M4" 1 "$AUW" || { fail "compile uw-mtf-hookfuncs-body"; exit 1; }
if ! python3 -I -B "$VXM" \
    --before-tree "$BUW" --after-tree "$UW_M4" \
    --before-dylib "$BUW/build/MacStatusBarCore.dylib" --before-dsym-dir "$BUW/.theos/obj" \
    --after-dylib "$UW_M4/build/MacStatusBarCore.dylib" --after-dsym-dir "$UW_M4/.theos/obj" \
    --allow "$UW_ALLOW" --archs "arm64" --checks hook_funcs --out "$UW_M4/out" > "$UW_M4/vxm.log" 2>&1 && \
   grep -q "^hook_funcs: FAIL" "$UW_M4/vxm.log" && grep -q "unexplained 1 / gone 0" "$UW_M4/vxm.log"; then
    pass "caught (hook_funcs): altered Mach-O body in paired \$_ungrouped\$ -> \$MSBDControlCenterMain\$ hook"
else
    cat "$UW_M4/vxm.log"
    fail "not caught (want hook_funcs: FAIL unexplained 1 / gone 0): altered Mach-O body in ungrouped-wrap hook"
fi

# Made-to-fail UW2b (verify-x-equiv.py run_funcs_compare): ungrouped-wrap without allow rule fails hook_funcs on gone symbols
UW_M5="$W/uw-mtf-hookfuncs-noallow"
if ! python3 -I -B "$VXM" \
    --before-tree "$BUW" --after-tree "$AUW" \
    --before-dylib "$BUW/build/MacStatusBarCore.dylib" --before-dsym-dir "$BUW/.theos/obj" \
    --after-dylib "$AUW/build/MacStatusBarCore.dylib" --after-dsym-dir "$AUW/.theos/obj" \
    --archs "arm64" --checks hook_funcs --out "$UW_M5" > "$W/uw-noallow.log" 2>&1 && \
   grep -q "^hook_funcs: FAIL" "$W/uw-noallow.log" && grep -q "gone 2" "$W/uw-noallow.log"; then
    pass "caught (hook_funcs): ungrouped-wrap without allow rule fails with gone=2 in Mach-O"
else
    cat "$W/uw-noallow.log"
    fail "not caught (want hook_funcs: FAIL gone 2): ungrouped-wrap without allow rule"
fi

echo "-- 3. Real statusbar/ tree self-check + scratch made-to-fail copies --"
REPO_ROOT=$(cd .. && pwd)
CH="--ctor-host MSBDCoreInit.x --before-ctor-host MSBDCoreInit.x"   # (Wave 2 M02: the one %ctor is in statusbar/MSBDCoreInit.x)
if python3 -I -B "$VXM" --before-tree "$REPO_ROOT" --after-tree "$REPO_ROOT" $CH --checks hooks,hook_bodies,order --out "$W/real-self" > "$W/real-self.log" 2>&1; then
    pass "real statusbar/ tree against itself passes hooks, hook_bodies, order (release + debug)"
else
    cat "$W/real-self.log"
    fail "real statusbar/ tree against itself failed"
fi

REAL_SCRATCH="$W/real-mut"
mkdir -p "$REAL_SCRATCH/statusbar"
cp "$REPO_ROOT"/statusbar/Makefile "$REPO_ROOT"/statusbar/*.x "$REPO_ROOT"/statusbar/*.m "$REPO_ROOT"/statusbar/*.h "$REAL_SCRATCH/statusbar/" 2>/dev/null || true
ln -s "$REPO_ROOT/common" "$REAL_SCRATCH/common"

# Real mutant A: swap %init(CQChime) and %init(CQWake) in ChargeQuiet.x
cp "$REPO_ROOT/statusbar/ChargeQuiet.x" "$W/CQ.orig"
perl -0777 -pi -e 's/if \(chime\) %init\(CQChime\);\n    if \(wake\) %init\(CQWake\);/if (wake) %init(CQWake);\n    if (chime) %init(CQChime);/' "$REAL_SCRATCH/statusbar/ChargeQuiet.x"
if ! cmp -s "$W/CQ.orig" "$REAL_SCRATCH/statusbar/ChargeQuiet.x" && \
   ! python3 -I -B "$VXM" --before-tree "$REPO_ROOT" --after-tree "$REAL_SCRATCH" $CH --checks order --modes release --out "$W/rm1" > "$W/rm1.log" 2>&1 && \
   grep -q "^order: FAIL" "$W/rm1.log"; then
    pass "real statusbar/ mutant caught: swapped %init(CQChime) and %init(CQWake) in ChargeQuiet.x"
else
    cat "$W/rm1.log"
    fail "real statusbar/ mutant not caught: swapped %init in ChargeQuiet.x"
fi
cp "$W/CQ.orig" "$REAL_SCRATCH/statusbar/ChargeQuiet.x"

# Real mutant B: drop playChargingChimeIfAppropriate hook in ChargeQuiet.x
perl -0777 -pi -e 's/- \(void\)playChargingChimeIfAppropriate \{.*?\n\}\n//s' "$REAL_SCRATCH/statusbar/ChargeQuiet.x"
if ! cmp -s "$W/CQ.orig" "$REAL_SCRATCH/statusbar/ChargeQuiet.x" && \
   ! python3 -I -B "$VXM" --before-tree "$REPO_ROOT" --after-tree "$REAL_SCRATCH" $CH --checks hooks --modes release --out "$W/rm2" > "$W/rm2.log" 2>&1 && \
   grep -q "^hooks: FAIL" "$W/rm2.log"; then
    pass "real statusbar/ mutant caught: dropped %hook method in ChargeQuiet.x"
else
    cat "$W/rm2.log"
    fail "real statusbar/ mutant not caught: dropped %hook in ChargeQuiet.x"
fi
cp "$W/CQ.orig" "$REAL_SCRATCH/statusbar/ChargeQuiet.x"

# Real mutant C: change %new - (void)dm_layoutLogo return type in MSBDMenuBar.x
MBF=$(cd "$REPO_ROOT/statusbar" && grep -l '^- (void)dm_layoutLogo {' MSBDMenuBar.x *.x 2>/dev/null | head -1)   # (the menu bar module's file with it: 1.8.9.8 split MSBDMenuBar.x)
cp "$REPO_ROOT/statusbar/$MBF" "$W/MB.orig"
perl -pi -e 's/^- \(void\)dm_layoutLogo \{/- (BOOL)dm_layoutLogo { return NO;/' "$REAL_SCRATCH/statusbar/$MBF"
if ! cmp -s "$W/MB.orig" "$REAL_SCRATCH/statusbar/$MBF" && \
   ! python3 -I -B "$VXM" --before-tree "$REPO_ROOT" --after-tree "$REAL_SCRATCH" $CH --checks hooks --modes release --out "$W/rm3" > "$W/rm3.log" 2>&1 && \
   grep -q "^hooks: FAIL" "$W/rm3.log"; then
    pass "real statusbar/ mutant caught: %new type change on -dm_layoutLogo in StatusBar.x"
else
    cat "$W/rm3.log"
    fail "real statusbar/ mutant not caught: %new type change in StatusBar.x"
fi

[ "$rc" -eq 0 ] && echo "ALL PASS: test-verify-x-move" || echo "FAILED: test-verify-x-move"
exit "$rc"
