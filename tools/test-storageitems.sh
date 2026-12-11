#!/bin/bash
# test-storageitems.sh: "Show What's in System Data" (1.8.9.8, brief 144; always on since 1.8.9.9). test-storageitems.m runs the shared rules (common/StorageItems.h) and
# the root helper's measurement (macsettings/sshtoggled/StorageMeasure.h) on a scratch iPad tree (every path under a scratch folder through
# SI_TEST_ROOT; the row minimum lowered: no 500 MB files on the Mac), once in full (with a folder of 30,000 entries: the walk's memory must
# stay flat) and once each with a tiny entry cap, a tiny memory guard and a small depth cap (each must stop as incomplete); then the wiring: the helper
# measures only when asked (no timer), always on since 1.8.9.9 (no Settings switch, nothing reads the old key), the removal takes the result and
# its log, the Settings side hooks nothing with the hold off and keeps Apple's page as it is whenever the rows do not fit.
set -u
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-storageitems.XXXXXX"); W=$(cd "$W" && pwd -P)
trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
build() {   # <out> <root> [extra -D]   (GUARD: the memory guard in bytes; the Mac test process itself is far above the iPad's, so a large one by default)
    clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -framework CoreFoundation \
      -DSI_TEST_ROOT="\"$2\"" -DMSBD_SI_STATEDIR="\"$2/state\"" -DMSBD_SI_STATE="\"$2/state/storageitems.plist\"" -DMSBD_SI_LOG="\"$2/storageitems.log\"" \
      -DMSBD_SI_MIN_ROW=100000ULL -DMSBD_SI_MEM_GUARD=${GUARD:-8589934592ULL} ${3:-} -o "$1" test-storageitems.m
}
mkdir -p "$W/full" "$W/cap" "$W/mem" "$W/depth"
if ! build "$W/tsi" "$W/full"; then echo "FAIL  test-storageitems.m does not build"; exit 1; fi
"$W/tsi" > "$W/out" 2>&1 || fails=1
cat "$W/out"
grep -q "^PASS  sealed" "$W/out" || fails=1
if ! build "$W/tsic" "$W/cap" -DMSBD_SI_MAX_ENTRIES=10ULL; then echo "FAIL  the capped build does not build"; exit 1; fi
"$W/tsic" cap > "$W/outc" 2>&1 || fails=1
cat "$W/outc"
if ! GUARD=1ULL build "$W/tsim" "$W/mem"; then echo "FAIL  the memory-guard build does not build"; exit 1; fi
"$W/tsim" mem > "$W/outm" 2>&1 || fails=1
cat "$W/outm"
if ! build "$W/tsid" "$W/depth" -DSI_MAX_DEPTH=3; then echo "FAIL  the depth-cap build does not build"; exit 1; fi
"$W/tsid" depth > "$W/outd" 2>&1 || fails=1
cat "$W/outd"

H=../macsettings/sshtoggled/main.m; M=../macsettings/sshtoggled/StorageMeasure.h; X=../macsettings/StorageItems.x; C=../common/StorageItems.h
P=../statusbar/macstatusbarprefs/Resources/Root.plist; R=../layout/DEBIAN/postrm
check "helper: StorageMeasure.h is part of the root helper, and the measure request is registered before dispatch_main (nothing else starts it)" \
  "grep -q '^#include \"StorageMeasure.h\"' $H && awk '/notify_register_dispatch\(MSBD_SI_MEASURE, &t11, dispatch_get_main_queue\(\), \^\(int t\) \{ SIMeasureRequest\(\); \}\);/{f=1} f&&/^        dispatch_main\(\);/{print \"ok\"; exit}' $H | grep -q ok \
   && [ \$(grep -c 'SIMeasureRequest()' $H) = 1 ] && ! grep -q 'dispatch_source_create\|NSTimer\|dispatch_after' $M"
check "helper: a request with the hold off (MSBD_SI_ON 0) measures nothing; one at a time; a repeat within MSBD_SI_MIN_INTERVAL re-posts the last result" \
  "awk '/^static void SIMeasureRequest\(void\) \{/{f=1} f&&/if \(running\) return;/{a=1} f&&a&&/if \(!SIEnabled\(\)\) return;/{b=1} f&&b&&/now - last < MSBD_SI_MIN_INTERVAL/{print \"ok\"; exit}' $M | grep -q ok"
check "helper: the walk is throttled (disk I/O throttle on its own thread, utility QoS) and given back the default I/O policy after" \
  "grep -q 'setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_THROTTLE);' $M && grep -q 'setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_DEFAULT);' $M && grep -q 'QOS_CLASS_UTILITY' $M"
check "helper: never through a symlink, never across a mount point (folders opened with O_NOFOLLOW; a mount point, or another device, not entered)" \
  "grep -q 'int cfd = openat(L->fd, e.name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);' $M && grep -q 'if (e.mnt & DIR_MNTSTATUS_MNTPOINT) continue;' $M \
   && grep -q 'cst.st_dev != rst.st_dev' $M && grep -q 'int rfd = open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);' $M"
check "helper: the walk's memory does not grow with a folder's size (no fts; one open folder and one fixed bulk buffer per level, a depth cap)" \
  "! grep -q 'fts_open\|fts_read\|<fts.h>' $M && grep -q '^#define SI_BULK_BUF 16384' $M && grep -q 'getattrlistbulk(L->fd, &al, L->buf, SI_BULK_BUF' $M \
   && grep -q '^#define SI_MAX_DEPTH 96' $M"
check "helper: an entry the parse cannot place stops the walk as incomplete (layout: Apple's page), never a silent short count" \
  "grep -q 'if (!used) { ws->incomplete = kSIStopLayout; break; }' $M && grep -q 'case kSIStopLayout: return \"layout\";' $M"
check "helper: it reads its own footprint as it walks and before each set growth, stops under the guard below iPadOS's limit, and logs the peak" \
  "grep -q 'if ((ws->entries & 1023) == 0 && !SIMemOK(ws, 0)) break;' $M && grep -q 'if (!SIMemOK(ws, nc \* sizeof(uint64_t))) return -1;' $M \
   && grep -q 'dlsym(RTLD_DEFAULT, \"memorystatus_control\")' $M && grep -q 'peak %.1f MB, guard %.1f MB, limit %.1f MB' $M \
   && grep -q '^#define MSBD_SI_MEM_GUARD 0' $M"
check "helper: the log gets kinds and totals only (no row name, no path)" \
  "! grep -n 'SILog(@' $M | grep -q '@\"name\"\|fts_path\|named\|%s\|path'"
check "the shipped helper uses the real paths (SI_TEST_ROOT empty unless a test sets it)" "grep -q '^#define SI_TEST_ROOT \"\"' $M"
check "always on (1.8.9.9, KT 10 Dec): no Settings switch, no key, no default, no change notification; the hold MSBD_SI_ON is 1" \
  "python3 -I -c \"
import plistlib,sys
items=plistlib.load(open('$P','rb'))['items']
sys.exit(1 if [i for i in items if i.get('key')=='storageItems' or i.get('id')=='STORAGE_ITEMS' or 'storageItems' in str(i.get('PostNotification',''))] else 0)\" \
   && grep -q '^#define MSBD_SI_ON       1 ' $C && ! grep -q 'MSBD_SI_KEY\|MSBD_SI_DEFAULT\|MSBD_SI_CHANGED' $C $X $M"
check "always on: nothing outside tools/ reads the old switch (key, its notification); both readers take MSBD_SI_ON and read no preferences" \
  "! grep -rl --include='*.x' --include='*.xm' --include='*.m' --include='*.mm' --include='*.h' --include='*.c' --include='*.plist' --exclude-dir=.theos --exclude-dir=tools --exclude-dir=packages -e 'MSBD_SI_KEY' -e 'storageItems' .. | grep -q . \
   && grep -q '^static const BOOL gSIOn = MSBD_SI_ON;' $X && grep -q '^static BOOL SIEnabled(void) { return MSBD_SI_ON; }' $M \
   && ! grep -q 'CFPreferences' $X && ! grep -q 'CFPreferences' $M && ! grep -q 'storageItems\|MSBD_SI_KEY' $H"
check "always on: Apple Apps keeps its four switches in their order, its footer without the storage sentence" \
  "python3 -I -c \"
import plistlib,sys
items=plistlib.load(open('$P','rb'))['items']
g=[n for n,x in enumerate(items) if x.get('id')=='APPLE_APPS_GROUP'][0]
e=[n for n,x in enumerate(items) if n>g and x.get('cell')=='PSGroupCell'][0]
keys=[x.get('key') for x in items[g+1:e]]
sys.exit(0 if keys==['appStoreUpdatesTab','enabled','sidebarSearch','sidebarTweaks'] and items[g].get('footerText')=='The Updates tab replaces the Arcade tab.' else 1)\""
check "removal: the postrm takes the last result, a temporary one and the log" \
  "grep -q 'rm -f \"\$S/storageitems.plist\" \"\$S\"/storageitems.plist.\*.tmp /var/jb/var/log/msbd-storageitems.log /var/jb/var/log/msbd-storageitems.log.old' $R \
   && grep -q '/storageitems.plist\"' $C && grep -q 'storageitems.plist.%d.tmp\|%s.%d.tmp' $M"
check "Settings: part of MacSettings (Settings only), its release marker set where the hooks go in" \
  "grep -q '^MacSettings_FILES = .* StorageItems.x' ../macsettings/Makefile && [ \$(grep -c 'DM_FEATURE_MARK(\"storage-items\");' $X) = 2 ]"
check "Settings: nothing hooked with the hold off (every %init is in SITryInstall, which returns first when it is off)" \
  "awk '/^static void SITryInstall\(void\) \{/{f=1; getline; if (\$0 ~ /if \(!gSIOn\) return;/) print \"ok\"; exit}' $X | grep -q ok \
   && [ \$(grep -c '%init(' $X) = \$(awk '/^static void SITryInstall\(void\) \{/{f=1} f&&/%init\(/{n++} f&&/^}/{print n; exit}' $X) ]"
check "Settings: Apple's page stays as it is when a part does not fit in its figure (both pages: the Preboot part in iPadOS's, the rest in the page's own System Data) or the result is old or incomplete" \
  "grep -q 'fits = page && MSBDSIFitsSplit(osFig, osPart, other, total - osPart);' $X && grep -q '!sysOK || !MSBDSIFitsSplit(sysData, osPart, sdData, sdPart)) {' $X \
   && grep -q 'if (!gSIRows || !MSBDSIFresh(SIUsedNow(), gSIUsedThen, gSIComplete)) return nil;' $X && grep -q 'long long o = t - a - cats;' $X && ! grep -q 'used - (uint64_t)cats' $X"
check "Settings (1.8.9.9): the Preboot part only on 16 and later (SIOSPart), the list's iPadOS row hooked only there, a result without each row's volume not shown" \
  "grep -q 'if (!MSBDSIPrebootInOS(major)) return 0;' $X && grep -q 'void \*fs = MSBDSIPrebootInOS(' $X && grep -q '|| !\[pre isKindOfClass:NSNumber.class\]) { bad = YES; break; }' $X \
   && grep -q '\[d\[@\"v\"\] intValue\] != 2;' $X && grep -q 'rows\[i\]\[@\"preboot\"\] = @(pre\[i\]);' $M && grep -q 'if (jbOnPreboot) memcpy(pre, bytes, sizeof pre);' $M"
check "Settings: only our ids are answered by the record, icon and name stand-ins (every other id goes to Apple's code)" \
  "[ \$(grep -c 'MSBDSIIsOurs(' $X) -ge 4 ] && grep -q 'isEqualToString:kSICategory\]) return @\"Jailbreak\";' $X"
check "Settings: our rows can never be deleted or offloaded (Apple's pseudo-app answers)" \
  "grep -q '\"isDeletable\", \"isDemotable\", \"isDemoted\"' $X && grep -q '(IMP)pa_no);' $X"
check "Settings: the row icons: the cells' own setIcon: (15-16) and ISBundleIdentifierIcon (17-18; ISIcon has no initWithBundleIdentifier:), our rows only" \
  "grep -q '^%hook STStorageTableCell\$' $X && grep -q '^%hook STStorageAppHeaderCell\$' $X && [ \$(grep -c 'UIImage \*i = SICellIcon(self, icon);' $X) = 2 ] \
   && grep -q '^%hook ISBundleIdentifierIcon\$' $X && ! grep -q '^%hook ISIcon\$' $X && grep -q 'if (!SIIsPseudo(app)) return icon;' $X"
check "Settings: no init sent through a cast objc_msgSend (ARC releases what a nil-returning init already freed: the 18.5 crash of 8 Dec)" \
  "! grep -nE 'objc_msgSend\)\(\[[^]]* alloc\]' $X && [ \$(grep -c '\[\[[A-Za-z_(\"]*[^]]* alloc\] initWithBundleIdentifier:' $X) = 3 ]"
EM=$(printf '\342\200\224')
check "Settings: no em dash in what the user reads" "! grep -n \"\\\"[^\\\"]*\$EM\" $X $M | grep -q ."
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
