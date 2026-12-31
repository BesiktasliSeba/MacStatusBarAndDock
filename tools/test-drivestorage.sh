#!/bin/bash
# FEATURE: storage-items
# test-drivestorage.sh: iPad Storage's external drive breakdown (1.9.1). test-drivestorage.c runs the shared rules
# (common/DriveStorage.h) on real scratch folders (-O2 and ASan/UBSan): kind classification, mount source and LiveFiles rules
# (adversarial spellings too), connected drives from a mount table, volume UUID cache key, flat-memory getattrlistbulk scan
# (kinds, 64 largest top folders, hard link once, clone once, no symlink or FIFO counted, unreadable folder, caps: entries/time/
# depth/memory, cancel, 30,000-entry flat memory growth < 1.5 MB) and freshness-aware per-volume cache; test-drivestorage-state.m
# tests DriveStorageState.h (-O2 and ASan/UBSan) and executes DriveStorageMeasure.h at runtime (atomic 0644 plist, sealed log,
# cache hit, cache invalidation on change, multi-drive cancel isolation, unplug prune, memory guard stop); plus wiring and
# made-to-fail mutation checks.
set -u
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-drivestorage.XXXXXX"); W=$(cd "$W" && pwd -P)
trap 'chmod -R u+rwx "$W" 2>/dev/null; rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

echo "-- 1. Rules & flat-memory scan (-O2, then ASan + UBSan)"
if ! clang -std=c11 -O2 -Wall -Wextra -Werror -o "$W/tds-o2" test-drivestorage.c; then
    echo "FAIL  test-drivestorage.c (-O2) does not build"; exit 1
fi
mkdir -p "$W/run-o2" "$W/run-san"
if ! "$W/tds-o2" "$W/run-o2" > "$W/out-o2" 2>&1 || ! grep -q '^PASS' "$W/out-o2"; then fails=1; fi
cat "$W/out-o2"

if ! clang -std=c11 -O1 -g -Wall -Wextra -Werror -fsanitize=address,undefined -fno-omit-frame-pointer -o "$W/tds-san" test-drivestorage.c; then
    echo "FAIL  test-drivestorage.c (ASan+UBSan) does not build"; exit 1
fi
if ! ASAN_OPTIONS=detect_leaks=0 "$W/tds-san" "$W/run-san" --quick > "$W/out-san" 2>&1 || ! grep -q '^PASS' "$W/out-san"; then fails=1; fi
cat "$W/out-san"

echo "-- 2. State validation & live DriveStorageMeasure.h runtime (-O2, ASan+UBSan, tiny memory guard)"
mkdir -p "$W/helper-o2" "$W/helper-san" "$W/helper-mem"
build_state() {
    local out=$1 root=$2 guard=$3 flags=$4
    clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -Wno-unused-parameter $flags -framework Foundation -framework CoreFoundation \
        -DDS_RUN_HELPER=1 -DMSBD_SI_STATEDIR="\"$root/state\"" -DMSBD_SI_STATE="\"$root/state/storageitems.plist\"" \
        -DMSBD_SI_LOG="\"$root/storageitems.log\"" -DMSBD_SI_MEM_GUARD="$guard" \
        -o "$out" test-drivestorage-state.m
}
if ! build_state "$W/tdss-o2" "$W/helper-o2" "8589934592ULL" "-O2"; then
    echo "FAIL  test-drivestorage-state.m (-O2) does not build"; exit 1
fi
if ! "$W/tdss-o2" "$W/helper-o2" > "$W/outs-o2" 2>&1 || ! grep -q '^PASS' "$W/outs-o2"; then fails=1; fi
cat "$W/outs-o2"

if ! build_state "$W/tdss-san" "$W/helper-san" "8589934592ULL" "-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer"; then
    echo "FAIL  test-drivestorage-state.m (ASan+UBSan) does not build"; exit 1
fi
if ! ASAN_OPTIONS=detect_leaks=0 "$W/tdss-san" "$W/helper-san" > "$W/outs-san" 2>&1 || ! grep -q '^PASS' "$W/outs-san"; then fails=1; fi
cat "$W/outs-san"

if ! build_state "$W/tdss-mem" "$W/helper-mem" "1ULL" "-O1"; then
    echo "FAIL  test-drivestorage-state.m (tiny mem guard) does not build"; exit 1
fi
if ! "$W/tdss-mem" "$W/helper-mem" --tinymem > "$W/outs-mem" 2>&1 || ! grep -q '^PASS' "$W/outs-mem"; then fails=1; fi
cat "$W/outs-mem"

mkdir -p "$W/helper-hold"
if ! build_state "$W/tdss-hold" "$W/helper-hold" "8589934592ULL" "-O1 -DMSBD_SI_DRIVES=0"; then
    echo "FAIL  test-drivestorage-state.m (MSBD_SI_DRIVES=0) does not build"; exit 1
fi
if ! "$W/tdss-hold" "$W/helper-hold" > "$W/outs-hold" 2>&1 || ! grep -q '^PASS' "$W/outs-hold"; then fails=1; fi
cat "$W/outs-hold"

if printf '#include "DriveStorageMeasure.h"\n' | clang -fsyntax-only -fobjc-arc -Wall -Werror -Wno-unused-function -I../macsettings/sshtoggled -I../common -x objective-c - > "$W/cc" 2>&1; then
    echo "PASS  header: DriveStorageMeasure.h compiles on its own (syntax, repo warning flags)"
else
    echo "FAIL  header: DriveStorageMeasure.h does not compile on its own"; cat "$W/cc"; fails=1
fi

SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FWK="$SDK/System/iOSSupport/System/Library/Frameworks"
if [ -d "$FWK/UIKit.framework" ]; then
    if clang -fsyntax-only -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FWK" -F "$FWK" \
         -fobjc-arc -Wall -Wextra -Werror -I../common -include ../common/Texts.h ../macsettings/StorageDrives.m > "$W/cc-ui" 2>&1; then
        echo "PASS  Settings UI: StorageDrives.m compiles cleanly under Mac Catalyst UIKit (-Wall -Wextra -Werror)"
    else
        echo "FAIL  Settings UI: StorageDrives.m failed Mac Catalyst UIKit compile"; cat "$W/cc-ui"; fails=1
    fi
fi

broke_scan() {   # broke_scan <what> <exact old text> <new text>: a copy of DriveStorageMeasure.h that must fail the live run
    local d="$W/bs$((++bsn))"; mkdir -p "$d/macsettings/sshtoggled" "$d/tools" "$d/run"; ln -s "$PWD/../common" "$d/common"; cp ../macsettings/sshtoggled/*.h "$d/macsettings/sshtoggled/"
    A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' ../macsettings/sshtoggled/DriveStorageMeasure.h > "$d/macsettings/sshtoggled/DriveStorageMeasure.h"; cp test-drivestorage-state.m "$d/tools/"
    if cmp -s ../macsettings/sshtoggled/DriveStorageMeasure.h "$d/macsettings/sshtoggled/DriveStorageMeasure.h"; then echo "FAIL  broken copy ($1): its line is not there"; fails=1; return; fi
    if ! (cd "$d/tools" && build_state "$d/t" "$d/run" "8589934592ULL" "-O1") > "$d/log" 2>&1; then echo "FAIL  broken copy ($1) does not build"; cat "$d/log" | head -5; fails=1; return; fi
    "$d/t" "$d/run" > "$d/log" 2>&1 && { echo "FAIL  not caught: $1"; fails=1; return; }
    grep -q '^FAIL  eject' "$d/log" && echo "PASS  caught: $1" || { echo "FAIL  not caught by an eject row: $1"; fails=1; }
}
bsn=0
broke_scan "the scan goes on through an eject" 'if (__atomic_load_n(&gDSHold, __ATOMIC_SEQ_CST))' 'if (0)'
broke_scan "nobody waits for it" 'dispatch_semaphore_wait(idle, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));' ''
broke_scan "a scan that was cut is not asked for again" '__atomic_store_n(&gDSCut, 1, __ATOMIC_SEQ_CST);' ''
broke_scan "one is asked for after every eject" 'if (__atomic_exchange_n(&gDSCut, 0, __ATOMIC_SEQ_CST))' ''

echo "-- 3. Wiring checks"
H=../macsettings/sshtoggled/main.m; M=../macsettings/sshtoggled/DriveStorageMeasure.h; S=../common/DriveStorage.h; T=../common/DriveStorageState.h
E=../common/DriveEject.h; R=../layout/DEBIAN/postrm; U=../macsettings/StorageDrives.m; MK=../macsettings/Makefile
check "helper: DriveStorageMeasure.h is part of the root helper and scans only on Settings' request (registered before dispatch_main; nothing else starts it)" \
  "grep -q '^#include \"DriveStorageMeasure.h\"' $H \
   && awk '/notify_register_dispatch\(MSBD_SI_DRIVE_SCAN, &t13, dispatch_get_main_queue\(\), \^\(int t\) \{ SIDSDriveRequest\(@\"Settings\"\); \}\);/{f=1} f&&/^        dispatch_main\(\);/{print \"ok\"; exit}' $H | grep -q ok \
   && [ \$(grep -c 'SIDSDriveRequest(' $H) = 1 ] && ! grep -q 'dispatch_source_create\|NSTimer\|dispatch_after' $M"
check "helper: at rest nothing runs; one pass at a time; a request that comes while one runs is done again after it" \
  "awk '/^static void DSDriveWork\(NSString \*why\) \{/{f=1} f&&/for \(;;\)/{a=1} f&&a&&/__atomic_exchange_n\(&gDSAgain, 0, __ATOMIC_SEQ_CST\)\) SIDSDriveRequest/{print \"ok\"; exit}' $M | grep -q ok \
   && grep -q 'if (gDSBusy) { __atomic_store_n(&gDSAgain, 1, __ATOMIC_SEQ_CST); return; }' $M && grep -q 'QOS_CLASS_UTILITY' $M"
check "helper: an eject stops the scan first, waits until it has let go of the drive, and lets it go on at the end (700)" \
  "awk '/^static void EjectRequest/{f=1} f&&/SIDSEjectBegins\(\);/{a=1} f&&a&&/SIDSEjectWait\(\);/{b=1} f&&b&&/MSBDRunHelperTimed\(kMSBDEjectHelperPath/{c=1} f&&c&&/gEjectBusy = 0;/{d=1} f&&d&&/SIDSEjectEnded\(\);/{print \"ok\"; exit} f&&/^}/{exit}' $H | grep -q ok"
check "helper: throttled disk I/O with @try/@catch and default policy always restored after" \
  "grep -q 'setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_THROTTLE);' $M && grep -q '@try {' $M && grep -q '@catch (NSException' $M \
   && grep -q 'setiopolicy_np(IOPOL_TYPE_DISK, IOPOL_SCOPE_THREAD, IOPOL_DEFAULT);' $M"
check "helper: flat-memory walk with memory guard (no fts; getattrlistbulk, depth cap, SIMemOK, peak logged)" \
  "! grep -q 'fts_open\|fts_read\|<fts.h>' $S $M && grep -q 'getattrlistbulk(L->fd, &al, L->buf, MSBD_DS_BULK_BUF' $S \
   && grep -q 'SIMemOK((SIStats \*)vctx, more)' $M && grep -q 'SIMemGuard(ws.limit)' $M && grep -q 'peak %.1f MB, guard %.1f MB, limit %.1f MB' $M"
check "helper: freshness-aware per-UUID cache, fsid-checked UUID key, gone drive pruned and re-checked before writing state" \
  "grep -q 'MSBDDSVolumeKeyForDrive(&drives\[i\], key, sizeof key)' $M && grep -q 'MSBDDSCachePrune(&gDSCache, keys, n);' $M \
   && grep -q 'MSBDDSCacheGetFresh(&gDSCache, items\[i\].key' $M && grep -q 'MSBDDSCachePutFresh(&gDSCache, items\[i\].key' $M \
   && grep -q 'MSBDDSCacheDrop(&gDSCache, items\[i\].key);' $M && grep -q 'int liveN = DSNowDrives(items, MSBD_DS_MAX_DRIVES);' $M \
   && grep -q 'return !MSBDDSDriveStillMounted(&c->drive);' $M"
check "helper: root's state file written in one step (0644, renamed in place), never through a link, then the update posted" \
  "grep -q 'lstat(MSBD_SI_STATEDIR, &st) != 0 || !S_ISDIR(st.st_mode)) return 0;' $M && grep -q '%s.%d.tmp' $M \
   && grep -q 'chmod(tmp.fileSystemRepresentation, 0644);' $M && grep -q 'rename(tmp.fileSystemRepresentation, MSBD_SI_DRIVE_STATE)' $M \
   && grep -q 'if (wrote) notify_post(MSBD_SI_DRIVE_UPDATED);' $M && grep -q 'MSBDDSResultEntry(@(items\[i\].key)' $M"
check "helper: sealed -- the log carries counts, totals and memory figures only, never a top folder name, path or contents" \
  "! grep -n 'SILog(@' $M | grep -q 't->name\|tops\[\|%s\|path\|mount\|scanRoot\|@\"name\"'"
check "rules: mount sources and LiveFiles paths come from the one shared parser (DriveEject.h and Finder call DriveStorage.h, no second copy)" \
  "grep -q 'MSBDDSIsLocalDiskSource(from.UTF8String)' $E && grep -q 'MSBDDSInLiveFiles(normalised.UTF8String)' $E \
   && ! grep -q 'hasPrefix:@\"/dev/disk\"' $E && ! grep -q 'hasPrefix:@kMSBDLiveFiles' $E \
   && grep -q 'MSBDDSIsLocalDiskSource(from.UTF8String)' ../statusbar/MSBDNativeWindowFinder.m && ! grep -q 'hasPrefix:@\"/dev/disk\"' ../statusbar/MSBDNativeWindowFinder.m \
   && [ \"\$(grep -c 'static inline int MSBDDSInLiveFiles' $S)\" = 1 ] && [ \"\$(grep -c 'static inline int MSBDDSLocalDiskNumber' $S)\" = 1 ]"
check "rules: the cache key is the volume UUID first (ATTR_VOL_UUID with FSOPT_NOFOLLOW), else common/DesktopVolumes.h's mount key" \
  "grep -q 'al.volattr = ATTR_VOL_INFO | ATTR_VOL_UUID;' $S && grep -q 'getattrlist(path, &al, &b, sizeof b, FSOPT_NOFOLLOW)' $S \
   && grep -q 'return MSBDVolKeyForMount(0, norm, source, NULL, totalBytes, out, cap);' $S"
check "rules: the scan never follows a link, never crosses a mount point, counts regular files only, hard links and clones once" \
  "grep -q 'openat(L->fd, e.name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)' $S && grep -q 'DIR_MNTSTATUS_MNTPOINT' $S \
   && grep -q 'if (cst.st_dev != rst.st_dev)' $S && grep -q 'if (e.type != kMSBDDSVReg) continue;' $S \
   && grep -q 'MSBDSIFileBytes(alloc, 1, priv, fl, first)' $S && grep -q 'r->state != kMSBDDSStateDone' $S"
check "removal: the postrm takes the drive state file and its temporary files (and still the storage items result and log)" \
  "grep -q '\"\$S/storageitems-drives.plist\" \"\$S\"/storageitems-drives.plist.\*.tmp' $R && grep -q '\"\$S/storageitems.plist\"' $R"
check "state: the reader rejects internal disks, booleans/floats, overflow, bad mounts/sources, and rebuilds clean dicts" \
  "grep -q 'MSBDDSIsInternalDiskNumber(dnum)' $T && grep -q 'CFBooleanGetTypeID()' $T && grep -q 'CFNumberIsFloatType' $T \
   && grep -q 'if (sum != bytes.unsignedLongLongValue) return nil;' $T && grep -q 'if (topSum > bytes.unsignedLongLongValue) return nil;' $T \
   && grep -q 'MSBDVolIsExternalKey(key.UTF8String)' $T"
EM=$(printf '\342\200\224')
check "Settings UI: StorageDrives.m is in MacSettings_FILES, guarded by MSBD_SI_DRIVES, marks storage-drives, type-checks hooks via HookTypes.h, and cancels EVFILT_FS watcher on disappear" \
  "grep -q '^MacSettings_FILES = .* StorageDrives.m' $MK && grep -q '^#define MSBD_SI_DRIVES *1' $S \
   && grep -q 'DM_FEATURE_MARK(\"storage-drives\");' $U && grep -q 'MSBDHookGroupTypesOK(sigs, count' $U \
   && grep -q 'EVFILT_FS, EV_ADD | EV_CLEAR, VQ_MOUNT | VQ_UNMOUNT' $U && grep -q 'dispatch_source_cancel(gSDMountSource);' $U \
   && ! grep -q 'NSTimer' $U && grep -q 'if (!DSDrivesEnabled()) return;' $M"
check "Settings UI: detail page reuses MSBDEjectAskHelper + MSBDEjectMessage on 16+ (MSBDDSCanEjectForMajor), never drills into top folders, never alters internal StorageItems.x figures" \
  "grep -q 'MSBDDSCanEjectForMajor(major, hasSK)' $U && grep -q 'MSBDEjectAskHelper(mount)' $U && grep -q 'MSBDEjectMessage(line, driveName' $U \
   && grep -q 'MSBDDSBarSegments(_total, _used, _kinds' $U && grep -q 'willSelectRowAtIndexPath:' $U \
   && ! grep -q 'STSizeOfSystemVolume\|SAAppSizer\|STSizeDict' $U"
check "Settings UI: the drive page closes through its entry in Settings' stack (MSBSettingsStack.h: 18's pages sit in hosting controllers), never by looking for itself in it" \
  "grep -q '^#import \"../statusbar/macstatusbarprefs/MSBSettingsStack.h\"' $U && grep -qF 'UIViewController *entry = MSBSSEntryOf(self, nav);' $U \
   && grep -qF '[nav popToViewController:stack[at - 1] animated:YES];' $U \
   && ! grep -q 'topViewController *[!=]= *self\|topViewController *[!=]= *strongSelf\|containsObject:self\]\|setViewControllers:' $U"
check "Settings UI: a drive gone or ejected closes the page on both routes, one stack change at a time, and again once the page is up" \
  "grep -qF 'NSDictionary *now = _ejected ? nil : [self sdCurrentModel];' $U && grep -qF 'strongSelf->_ejected = YES;' $U \
   && [ \$(grep -cF '[self sdClosePage];' $U) = 1 ] && grep -qF 'id<UIViewControllerTransitionCoordinator> moving = nav.transitionCoordinator;' $U \
   && awk '/^- \(void\)viewDidAppear:\(BOOL\)animated \{/{f=1} f&&/SDNotePageAppeared\(self, NO\);/{n=1} f&&n&&/sdRefreshFromState/{print \"ok\"; exit} f&&/^}/{exit}' $U | grep -q ok"
check "no em dash in what the user reads" "! grep -n \"\\\"[^\\\"]*\$EM\" $S $T $M $E $U | grep -q ."

echo "-- 4. Made-to-fail mutation checks (strict: compile must succeed, run must exit 1-127 with FAIL output)"
k=0
mtf_c() {
    local name=$1 expr=$2 d="$W/mc$((++k))"
    mkdir -p "$d/run"
    perl -0777 -pe "$expr" "$S" > "$d/DriveStorage.h"
    if cmp -s "$d/DriveStorage.h" "$S"; then echo "FAIL  mtf ($name): mutation unchanged"; fails=1; return; fi
    if ! clang -std=c11 -O1 -Wall -Wextra -Werror -I../common -DDS_HEADER="\"$d/DriveStorage.h\"" -o "$d/t" test-drivestorage.c 2>"$d/cc.txt"; then
        echo "FAIL  mtf ($name): mutant failed to compile"; cat "$d/cc.txt"; fails=1; return
    fi
    "$d/t" "$d/run" --quick > "$d/out.txt" 2>&1
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 128 ] && grep -q '^FAIL ' "$d/out.txt"; then
        echo "PASS  mtf caught: $name (exit $st)"
    else
        echo "FAIL  mtf NOT caught ($st): $name"; head -20 "$d/out.txt"; fails=1
    fi
}
mtf_state() {
    local name=$1 expr=$2 d="$W/ms$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$expr" "$T" > "$d/DriveStorageState.h"
    if cmp -s "$d/DriveStorageState.h" "$T"; then echo "FAIL  mtf ($name): mutation unchanged"; fails=1; return; fi
    if ! clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I../common -DDSS_HEADER="\"$d/DriveStorageState.h\"" -framework Foundation -framework CoreFoundation -o "$d/t" test-drivestorage-state.m 2>"$d/cc.txt"; then
        echo "FAIL  mtf ($name): mutant failed to compile"; cat "$d/cc.txt"; fails=1; return
    fi
    "$d/t" > "$d/out.txt" 2>&1
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 128 ] && grep -q '^FAIL ' "$d/out.txt"; then
        echo "PASS  mtf caught: $name (exit $st)"
    else
        echo "FAIL  mtf NOT caught ($st): $name"; head -20 "$d/out.txt"; fails=1
    fi
}
mtf_c "accepting any scheme (smb://disk0/share) in MSBDDSLocalDiskNumber" 's/if \(!ok\) return 0;/if (!ok && 0) return 0;/'
mtf_c "dropping top-64 largest eviction (keeping first 64 in readdir order)" 's/if \(bytes > r->tops\[minIdx\]\.bytes \|\| \(bytes == r->tops\[minIdx\]\.bytes && strcmp\(name, r->tops\[minIdx\]\.name\) < 0\)\)/if (0 \&\& (bytes > r->tops[minIdx].bytes || (bytes == r->tops[minIdx].bytes \&\& strcmp(name, r->tops[minIdx].name) < 0)))/'
mtf_c "ignoring cache freshness stamp in MSBDDSCacheGetFresh" 's/if \(!sl->hasStamp \|\| sl->totalBytes != totalBytes \|\| sl->usedBytes != usedBytes\n            \|\| sl->rootMtimeSec != mtimeSec \|\| sl->rootMtimeNsec != mtimeNsec\) return NULL;/if (0 \&\& (!sl->hasStamp || sl->totalBytes != totalBytes || sl->usedBytes != usedBytes || sl->rootMtimeSec != mtimeSec || sl->rootMtimeNsec != mtimeNsec)) return NULL;/'
mtf_c "following directory symlinks (removing O_NOFOLLOW and admitting VLNK)" 's/if \(e\.type == kMSBDDSVDir\) \{/if (e.type == kMSBDDSVDir || e.type == 5) {/; s/openat\(L->fd, e\.name, O_RDONLY \| O_DIRECTORY \| O_NOFOLLOW \| O_CLOEXEC\)/openat(L->fd, e.name, O_RDONLY | O_DIRECTORY | O_CLOEXEC)/'
mtf_state "accepting internal disk0/disk1 in MSBDDSStateFrom" 's/\|\| MSBDDSIsInternalDiskNumber\(dnum\)\) return nil;/|| (0 \&\& MSBDDSIsInternalDiskNumber(dnum))) return nil;/g'
mtf_state "accepting CFBoolean @YES as valid integer in MSBDDSNumber" 's/if \(CFGetTypeID\(ref\) == CFBooleanGetTypeID\(\)\) return NO;/if (0 \&\& CFGetTypeID(ref) == CFBooleanGetTypeID()) return NO;/'
mtf_c "offering Eject on iPadOS 15 in MSBDDSCanEjectForMajor" 's/return \(majorVersion >= 16 && hasStorageKit\) \? 1 : 0;/return (majorVersion >= 15 && hasStorageKit) ? 1 : 0;/'
mtf_c "dropping minimum visible bar slice width on multi-TB drives in MSBDDSBarSegments" 's/if \(w < effMin\) \{/if (0 \&\& w < effMin) {/; s/if \(fillW < minFill\) fillW = minFill;/if (0 \&\& fillW < minFill) fillW = minFill;/'

[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
