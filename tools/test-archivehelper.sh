#!/bin/bash
# FEATURE: finder-native
# Mac test of the way between Finder and msbdarchive: Finder's end (statusbar/ArchiveChannel.h) and the real helper (archivehelper/), started as the root
# helper does it: lists, unpacks, makes, asks for passwords, Cancel, a helper that dies or stands still, too much memory. And the wiring in the sources.
set -e
cd "$(dirname "$0")"
W=$(cd "$(mktemp -d /tmp/ah.XXXXXX)" && pwd -P); trap 'rm -rf "$W"' EXIT
. ./archive-lib.sh
archive_lib "$W/lib" -O1 || { echo "FAIL  libarchive does not build"; exit 1; }
clang -O1 -c -DMSBD_ARCH_TEST "${ARCH_INC[@]}" -Wall -o "$W/e.o" ../archivehelper/Engine.c; clang -O1 -c -Wall -o "$W/n.o" ../archivehelper/Names.c
clang -O1 -fobjc-arc -Wall -DMSBD_ARCH_TEST "${ARCH_INC[@]}" -o "$W/msbdarchive" ../archivehelper/main.m "$W/e.o" "$W/n.o" "$W/lib/libla.a" "${ARCH_LIBS[@]}" -framework Foundation
clang -O1 -fobjc-arc -Wall -Wno-unused-function -Wno-arc-retain-cycles -o "$W/t" test-archivehelper.m -framework Foundation
clang -O1 -fobjc-arc -Wall -Wno-unused-function -o "$W/fake" test-archivehelper-fake.m -framework Foundation
fails=0
"$W/t" "$W" "$W/msbdarchive" "$W/fake" || fails=1
sleep 1; if pgrep -f "$W/msbdarchive" >/dev/null || ps -axo command | grep -v grep | grep -q "$W/msbdarchive"; then echo "FAIL  a helper is left running"; fails=1; else echo "PASS  no helper is left running"; fi
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
S=../macsettings/sshtoggled/main.m; M=../archivehelper/main.m
check "the root helper: eight starts wait at most" "awk '/^static void ArchiveRequest/,/^}/' $S | awk '/if \(gArchiveBusy >= 8\)/{a=1} a && /gArchiveBusy\+\+/{print \"ok\"; exit}' | grep -q ok"
check "the root helper: reads the request, takes it away, checks it, and starts msbdarchive with its id alone" \
  "awk '/^static void ArchiveRequest/,/^}/' $S | awk '/Asked\(kMSBDAskArchive, NULL, &old\)/{d=1} d && /MSBDArchRequestFrom\(v,/{e=1} e && /char \*args\[\] = \{ \"msbdarchive\", \(char \*\)rid.UTF8String, NULL \};/{print \"ok\"; exit}' | grep -q ok"
check "  ... at its post and at each start, and never starts over in the middle" \
  "grep -q 'notify_register_dispatch(kMSBDArchiveRequestName' $S && grep -q '^        ArchiveRequest(@\"daemon start\")' $S && grep -qF 'if (gArchiveBusy) { gWorkWhileBusy |= work; return; }' $S"
check "msbdarchive gives up root before it connects, and stops when it can't" \
  "awk '/^static int Run/,/^}/' $M | awk '/setgroups\(1, &g\) != 0 \|\| setgid\(GROUP_ID\) != 0 \|\| setuid\(USER_ID\) != 0\) return 5/{a=1} a && /setgid\(0\) == 0\)\)\) return 5/{b=1} b && /connect\(gSock/{print \"ok\"; exit}' | grep -q ok"
check "  ... and before that step it writes nothing, by name or otherwise" \
  "[ \$( { awk '/^int main/,/^}/' $M; awk '/^static int Run/,/setuid\(USER_ID\) != 0\) return 5/' $M; } | grep -cE '[^a-z_](f?open(at)?|creat|fopen|mkdir(at)?|rename(at)?|unlink(at)?|rmdir|symlink(at)?|link(at)?|l?chown|fchown(at)?|f?chmod(at)?|truncate|copyfile|clonefile|setxattr|write[A-Z][a-zA-Z]*)[ (:]') = 0 ]"
check "only a msbdarchive that root started hears a job, and Finder asks that before it says anything" \
  "grep -q '^#define MSBD_ARCH_FROM_ROOT YES' ../statusbar/ArchiveChannel.h && grep -qF 'MSBDArchPeerIs(c, MSBDArchHelper(), MSBD_ARCH_FROM_ROOT, &pid) && [(hello' ../statusbar/ArchiveChannel.h && grep -qF 'if (fromRoot && (proc_pidinfo(' ../common/ArchiveFrames.h"
check "its job starts as a standard daemon, not in the background class it would get from the root helper (5 MB a second)" "grep -qF 'if (posix_spawnattr_setprocesstype_np) posix_spawnattr_setprocesstype_np(&at, DAEMON_STANDARD);' $M"
check "a password is never in a log, a preference or an argument" "! grep -n 'NSLog\|os_log\|printf.*pass' ../archivehelper/main.m ../archivehelper/Engine.c ../statusbar/ArchiveChannel.h"
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
