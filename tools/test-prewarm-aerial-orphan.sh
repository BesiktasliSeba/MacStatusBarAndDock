#!/bin/bash
# test-prewarm-aerial-orphan.sh -- Headless logic, ASan/UBSan, wiring, and made-to-fail mutation tests (1.8.9.6):
# 1. Prewarm quit-set synthesis on reinstall without respring (sshtoggled EnrichQuitSetDataForDasd + StatusBar.x republish listener)
# 2. Aerial 3.0 / 5.x bottom scale-pill disablement so bottom-edge scroll drags pass through to the app
# 3. Orphan background-relaunched app process Force Quit (common/QuitPurge.h + StatusBar.x + MSBDSystemUtilities.m)
# 4. Shared atomic RecentlyOn writer (common/RecentSwitchNote.h) across LineSwitch.h and LockFirstPageRule.h
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-pao.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
rc=0

check() {
    if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi
}
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }

# ---- 1. C11 + ASan/UBSan + made-to-fail tests for QuitPurge.h orphan-process & RecentSwitchNote.h rules ----
cat > "$W/test_rules.c" <<'C11'
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include "QuitPurge.h"
#include "RecentSwitchNote.h"

static int gPass = 0, gFail = 0;
#define CHECK(c, m) do { if (c) gPass++; else { gFail++; fprintf(stderr, "FAIL: %s (line %d)\n", (m), __LINE__); } } while (0)

int main(const int argc, const char **argv) {
    (void)argc;
    const char *recPath = argv[1];

    // Orphan app executable matching (/private/var vs /var normalization, .appex exclusion)
    CHECK(MSBDQuitOrphanExecMatches("/Applications/MobileSlideShow.app/MobileSlideShow",
                                    "/Applications/MobileSlideShow.app/MobileSlideShow"),
          "system /Applications executable matches");
    CHECK(MSBDQuitOrphanExecMatches("/private/var/containers/Bundle/Application/1234/App.app/App",
                                    "/var/containers/Bundle/Application/1234/App.app/App"),
          "/private/var proc_pidpath matches /var executableURL");
    CHECK(MSBDQuitOrphanExecMatches("/var/containers/Bundle/Application/1234/App.app/App",
                                    "/private/var/containers/Bundle/Application/1234/App.app/App"),
          "/var proc_pidpath matches /private/var executableURL");
    CHECK(!MSBDQuitOrphanExecMatches("/Applications/MobileSlideShow.app/PlugIns/Widget.appex/Widget",
                                     "/Applications/MobileSlideShow.app/PlugIns/Widget.appex/Widget"),
          ".appex extension executable is never treated as main app process");
    CHECK(!MSBDQuitOrphanExecMatches("/usr/libexec/runningboardd", "/usr/libexec/runningboardd"),
          "non-.app daemon executable is never matched");
    CHECK(!MSBDQuitOrphanExecMatches("/Applications/MobileSlideShow.app/MobileSlideShow",
                                     "/Applications/Camera.app/Camera"),
          "different app executable does not match");

    // PID start-time verification against PID reuse before +0.15s SIGKILL fallback
    CHECK(MSBDQuitSameProcessInstance(32064, 150, 501, 501, 1700000100L, 45000L, 1700000100L, 45000L),
          "exact pid + uid + p_starttime matches same process instance");
    CHECK(!MSBDQuitSameProcessInstance(32064, 150, 501, 501, 1700000101L, 45000L, 1700000100L, 45000L),
          "PID reused with newer p_starttime tv_sec is rejected");
    CHECK(!MSBDQuitSameProcessInstance(32064, 150, 501, 501, 1700000100L, 45001L, 1700000100L, 45000L),
          "PID reused with newer p_starttime tv_usec is rejected");
    CHECK(!MSBDQuitSameProcessInstance(32064, 150, 0, 501, 1700000100L, 45000L, 1700000100L, 45000L),
          "different uid (root) is rejected");
    CHECK(!MSBDQuitSameProcessInstance(150, 150, 501, 501, 1700000100L, 45000L, 1700000100L, 45000L),
          "SpringBoard selfPid is rejected");
    CHECK(!MSBDQuitSameProcessInstance(1, 150, 501, 501, 1700000100L, 45000L, 1700000100L, 45000L),
          "pid <= 1 (launchd) is rejected");

    // Shared atomic RecentlyOn writer
    unlink(recPath);
    CHECK(MSBDRecentSwitchNoteWrite(recPath, 1000L, "com.besiktasliseba.macstatusbar", "lockFirstPage", "Fix View to First Page", 1, 999) == 1,
          "RecentSwitchNote writes enabled switch");
    CHECK(access(recPath, F_OK) == 0, "RecentlyOn file exists when switch turned on");
    CHECK(MSBDRecentSwitchNoteWrite(recPath, 1005L, "com.besiktasliseba.macstatusbar", "lockFirstPage", "Fix View to First Page", 0, 999) == 1,
          "RecentSwitchNote removes disabled switch");
    CHECK(access(recPath, F_OK) != 0, "RecentlyOn file unlinked when empty");

    if (gFail == 0) {
        printf("PASS: test_rules (%d checks)\n", gPass);
        return 0;
    }
    return 1;
}
C11

run_c11() {
    local QP=$1 RN=$2 d=$3 flags=$4 q=$5
    mkdir -p "$d"
    cp "$QP" "$d/QuitPurge.h" && cp ../common/CommandKey.h "$d/CommandKey.h" && cp "$RN" "$d/RecentSwitchNote.h" || return 99
    xcrun clang -std=c11 -Wall -Wextra -Werror -Wpedantic $flags -I"$d" -o "$d/tr" "$W/test_rules.c" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/tr" "$d/recent.txt")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

run_c11 ../common/QuitPurge.h ../common/RecentSwitchNote.h "$W/c11" "-O2" "" || rc=1
ASAN_OPTIONS=detect_leaks=0 run_c11 ../common/QuitPurge.h ../common/RecentSwitchNote.h "$W/asan" "-O1 -g -fsanitize=address,undefined" "" || rc=1

mtf_qp() {
    local label=$1 expr=$2 d="$W/mqp_$RANDOM"
    mkdir -p "$d"
    perl -0777 -pe "$expr" ../common/QuitPurge.h > "$d/QuitPurge.h"
    if cmp -s "$d/QuitPurge.h" ../common/QuitPurge.h; then echo "FAIL  mutation unchanged: $label"; rc=1; return; fi
    run_c11 "$d/QuitPurge.h" ../common/RecentSwitchNote.h "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $label"; else echo "FAIL  escaped ($st): $label"; rc=1; fi
}
mtf_qp "orphan exec match allowing .appex extensions" 's/if \(strstr\(a, "\.appex\/"\) != NULL \|\| strstr\(b, "\.appex\/"\) != NULL\) return false;//'
mtf_qp "orphan exec match missing /private/var normalization" 's/if \(strncmp\(path, "\/private\/var\/", 13\) == 0\) return path \+ 8;//'
mtf_qp "SIGKILL fallback ignoring p_starttime PID reuse" 's/return startSec == wantSec && startUsec == wantUsec;/(void)startSec; (void)startUsec; (void)wantSec; (void)wantUsec; return true;/'

# ---- 2. Objective-C execution test of sshtoggled prewarm quit-set synthesis on reinstall without respring ----
cat > "$W/test_prewarm_copy.m" <<'OBJC'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <unistd.h>

static int gPosts = 0;
#define notify_post(name) do { if (strcmp((name), "com.besiktasliseba.macstatusbar.prewarm.republish") == 0) gPosts++; } while (0)
#define CFPreferencesSynchronize(d, u, h) do { (void)(d); (void)(u); (void)(h); } while (0)
#define CFPreferencesCopyValue(k, d, u, h) ((CFPropertyListRef)NULL)

#define PREFSDIR TEST_PREFS_DIR
#include "PrewarmQuitSet.h"
#undef kMSBDPrewarmQuitSetFile
#define kMSBDPrewarmQuitSetFile TEST_QUIT_FILE
#include "PrewarmDefault.h"

static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL AsMobile(BOOL (^work)(void)) { return work(); }
static NSData *MobileFileData(NSString *p) { return [NSData dataWithContentsOfFile:p]; }
static NSDictionary *MobilePlist(NSString *p) { return [NSDictionary dictionaryWithContentsOfFile:p]; }

#include "cut_prewarm.inc"

int main(void) {
    @autoreleasepool {
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:@TEST_PREFS_DIR withIntermediateDirectories:YES attributes:nil error:nil];

        // Case A: dpkg -r deleted PrewarmQuitSet.plist and emptied prewarm.plist, while Prewarm Apps is OFF in macstatusbar.plist
        unlink(TEST_QUIT_FILE);
        unlink(TEST_PREFS_DIR "/com.besiktasliseba.macstatusbar.prewarm.plist");
        [@{ @"prewarmApps": @NO } writeToFile:@TEST_PREFS_DIR "/com.besiktasliseba.macstatusbar.plist" atomically:YES];
        gPosts = 0;
        int rcA = CopyQuitSetForDasd();
        NSData *writtenA = [NSData dataWithContentsOfFile:@TEST_QUIT_FILE];
        if (rcA != 0 || !MSBDPrewarmRefuseAllFromPlist(writtenA) || gPosts != 1) {
            fprintf(stderr, "FAIL: Case A (rc=%d refuseAll=%d posts=%d)\n", rcA, (int)MSBDPrewarmRefuseAllFromPlist(writtenA), gPosts);
            return 1;
        }

        // Case B: prewarm.plist has saved quitSet AND Prewarm Apps is OFF -> preserves quitSet AND sets refuseAll=true
        unlink(TEST_QUIT_FILE);
        [@{ @"quitSet": @[@"com.apple.Maps", @"com.apple.Stocks"] } writeToFile:@TEST_PREFS_DIR "/com.besiktasliseba.macstatusbar.prewarm.plist" atomically:YES];
        int rcB = CopyQuitSetForDasd();
        NSData *writtenB = [NSData dataWithContentsOfFile:@TEST_QUIT_FILE];
        NSSet *setB = MSBDPrewarmQuitSetFromPlist(writtenB);
        if (rcB != 0 || !MSBDPrewarmRefuseAllFromPlist(writtenB) || setB.count != 2 || ![setB containsObject:@"com.apple.Maps"]) {
            fprintf(stderr, "FAIL: Case B\n");
            return 1;
        }

        // Case C: Prewarm Apps is ON and prewarm.plist does not exist -> nothing synthesized (rc=1, no file)
        unlink(TEST_QUIT_FILE);
        unlink(TEST_PREFS_DIR "/com.besiktasliseba.macstatusbar.prewarm.plist");
        [@{ @"prewarmApps": @YES } writeToFile:@TEST_PREFS_DIR "/com.besiktasliseba.macstatusbar.plist" atomically:YES];
        int rcC = CopyQuitSetForDasd();
        if (rcC != 1 || Exists(@TEST_QUIT_FILE)) {
            fprintf(stderr, "FAIL: Case C (rc=%d)\n", rcC);
            return 1;
        }
        printf("PASS: prewarm reinstall synthesis (Cases A, B, C)\n");
        return 0;
    }
}
OBJC

run_prewarm() {
    local M=$1 d=$2 q=$3
    mkdir -p "$d/prefs"
    cp ../common/PrewarmQuitSet.h ../common/PrewarmDefault.h "$d/"
    {
        grep '^#define QUITSETPREFS ' "$M"
        fn "$M" 'static BOOL PrewarmAppsOffForMobile(void) {'
        fn "$M" 'static NSData *EnrichQuitSetDataForDasd(NSData *raw) {'
        fn "$M" 'static int CopyQuitSetForDasd(void) {'
    } > "$d/cut_prewarm.inc"
    xcrun clang -fobjc-arc -O2 -Wall -Wno-unused-function -Werror -I"$d" \
        -DTEST_PREFS_DIR="\"$d/prefs\"" -DTEST_QUIT_FILE="\"$d/prefs/PrewarmQuitSet.plist\"" \
        -framework Foundation -o "$d/tp" "$W/test_prewarm_copy.m" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/tp")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

run_prewarm ../macsettings/sshtoggled/main.m "$W/pw" "" || rc=1
perl -0777 -pe 's/d = EnrichQuitSetDataForDasd\(d\);/if (0) d = EnrichQuitSetDataForDasd(d);/' ../macsettings/sshtoggled/main.m > "$W/main_mtf.m"
if ! cmp -s "$W/main_mtf.m" ../macsettings/sshtoggled/main.m; then
    run_prewarm "$W/main_mtf.m" "$W/pw_mtf" "q"
    st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: sshtoggled dropping EnrichQuitSetDataForDasd leaves refuseAll missing"; else echo "FAIL  escaped: sshtoggled prewarm mutant"; rc=1; fi
else
    echo "FAIL  sshtoggled prewarm mutant unchanged"; rc=1
fi

# ---- 3. Wiring & made-to-fail check for Aerial _minusHandle disablement, StatusBar.x republish & orphan quit ----
# (Wave 2 modules: the republish listener is in MSBDCoreInit.x (M02), the orphan quit in MSBDWindowCore.x (M07), the Aerial pill in
#  MSBDLegacyEngines.x (M09): the checks read them together with StatusBar.x as one file)
S="$W/StatusBar-all.x"
cat ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x "$W/m07view.x" ../statusbar/MSBDLegacyEngines.x > "$S" || exit 1
U=../statusbar/MSBDSystemUtilities.m

check_aerial_minus() {
    local f=$1
    ! grep -q '@"_handleTR", @"_minusHandle"' "$f" || return 1
    fn "$f" 'static void DMAerial5Theme(UIView *stage) {' | grep -q 'if (minus.userInteractionEnabled) minus.userInteractionEnabled = NO;' || return 1
    fn "$f" 'static void DMAerial5ThemeIfChanged(UIView *stage) {' | grep -q '@"_minusHandle"' || return 1
    grep -q 'minus3.userInteractionEnabled = NO;' "$f" || return 1
}
check "StatusBar.x disables Aerial 3.0 and 5.x _minusHandle while unminimized and tracks it in DMAerial5ThemeIfChanged" "check_aerial_minus $S"
sed 's/@"_handleBL", @"_handleBR", @"_handleTL", @"_handleTR"/@"_handleBL", @"_handleBR", @"_handleTL", @"_handleTR", @"_minusHandle"/' "$S" > "$W/sb_minus_mtf.x"
if check_aerial_minus "$W/sb_minus_mtf.x"; then echo "FAIL  escaped: Aerial _minusHandle left touchable"; rc=1; else echo "PASS  caught: Aerial _minusHandle left touchable at alpha 0.011"; fi

check "StatusBar.x listens for MSB_PREWARM_REPUBLISH and terminates orphan processes in DMForceQuitBundle + Activity Monitor" \
    "grep -q 'notify_register_dispatch(MSB_PREWARM_REPUBLISH,' $S \
     && grep -q 'if (DMAppPid(bundleID) <= 0) DMQuitOrphanProcessesForBundle(bundleID);' $S \
     && grep -q 'MSBDCrashReporterRecordUserQuit(bundleID, pid);' $S \
     && grep -q 'MSBDCoreAppForOrphanPid(_selected.pid)' $U \
     && grep -q 'MSBDRecentSwitchNoteWrite(' ../common/LineSwitch.h \
     && grep -q 'MSBDRecentSwitchNoteWrite(' ../common/LockFirstPageRule.h"

check "no non-ASCII em dashes in new/edited headers or test" \
    "! grep -q \$'\\xe2\\x80\\x94' ../common/RecentSwitchNote.h ../common/QuitPurge.h test-prewarm-aerial-orphan.sh"

[ "$rc" -eq 0 ] && echo "ALL PASS: test-prewarm-aerial-orphan" || echo "FAILED: test-prewarm-aerial-orphan"
exit "$rc"
