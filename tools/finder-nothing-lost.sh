#!/bin/bash
# finder-nothing-lost.sh -- a release goes out only when Finder's file work, exactly as it is in this tree, went through tools/test-finderrandom.sh green
# (1.9.5.3: that test's first runs found files and tags that a move to a USB drive lost, which every other test had passed). verify-release.sh asks "check".
#   check          is this state of Finder's code on record, with enough trees? One line; exit 0 yes, 1 no
#   run [COUNT]    runs the test (500 trees, then its altered copies) on this Mac and puts a green one on record; about 15 minutes
#   record <log>   puts a run on record whose whole output is in <log> (made on another Mac or by hand); refused unless it is this tree's and green
#   sum            this state's check sum
# The record is a file of this Mac's user, for every copy of the tree here, and never in a commit: a run, not a claim. It goes by what the files hold.
set -u
cd "$(dirname "$0")/.." || exit 2
NEED=500
REC="${MSBD_NOTHING_LOST_RECORD:-$HOME/Library/Application Support/MSBD/finder-nothing-lost.txt}"
files() { ls statusbar/MSBDNativeWindowFinder.m statusbar/MSBDNativeWindowFinder.h statusbar/Finder*.h statusbar/ArchiveChannel.h statusbar/MacFolder.h \
  common/HandInto.h common/LinkAt.h common/DownloadPlace.h common/FinderNames.h common/FinderFolders.h common/DesktopVolumes.h common/DriveEject.h tools/test-finderrandom.m tools/test-finderrandom.sh; }
sum() { local f; f=$(files 2>/dev/null) || { echo "finder-nothing-lost: a file of Finder's is not where this script looks for it" >&2; return 1; }; shasum -a 256 $f | shasum -a 256 | cut -c1-64; }
S=$(sum) || exit 1
put() {   # <log>: its trees, green?
  local n; n=$(sed -n 's/^PASS  every file of \([0-9][0-9]*\) trees .*/\1/p' "$1" | head -1)
  [ -n "$n" ] && ! grep -q '^FAIL' "$1" && grep -q '^ALL PASS$' "$1" || { echo "not green, nothing put on record: $(grep -m1 '^FAIL' "$1" || tail -1 "$1")"; return 1; }
  grep -q "^SUM $S\$" "$1" || { echo "that run was not this tree's, nothing put on record"; return 1; }
  mkdir -p "$(dirname "$REC")" && echo "$S $n $(date '+%Y-%m-%d %H:%M')" >> "$REC" && echo "on record: $n trees"
}
case "${1:-}" in
  sum) echo "$S";;
  check)
    n=$(awk -v s="$S" '$1 == s && $2 > n { n = $2 } END { print n + 0 }' "$REC" 2>/dev/null); n=${n:-0}
    if [ "$n" -ge $NEED ]; then echo "Finder loses nothing: $n made-up trees went through this very code"; exit 0; fi
    echo "Finder's file work changed since its last green run ($n of $NEED trees on record): tools/finder-nothing-lost.sh run"; exit 1;;
  run)
    L=$(mktemp); trap 'rm -f "$L"' EXIT
    { echo "SUM $S"; COUNT="${2:-$NEED}" bash tools/test-finderrandom.sh; } 2>&1 | tee "$L"
    [ "$(sum)" = "$S" ] || { echo "Finder's code was changed during the run, nothing put on record"; exit 1; }
    put "$L";;
  record) [ -f "${2:-}" ] || { echo "usage: finder-nothing-lost.sh record <log>"; exit 2; }; put "$2";;
  *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 2;;
esac
