#!/bin/bash
# FEATURE: finder-native
# Mac test of the rules for archives in Finder (common/ArchiveRule.h): what is one, its parts, where an entry may be written. With made-to-fail copies.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
b() { clang -std=c11 -D_DARWIN_C_SOURCE -Wall -Wextra -Wno-unused-function -I"$1" -o "$2" test-archiverule.c; }
fails=0
b ../common "$W/t"; "$W/t" || fails=1
mtf() {
  mkdir -p "$W/$1"; sed "$2" ../common/ArchiveRule.h > "$W/$1/ArchiveRule.h"
  if cmp -s ../common/ArchiveRule.h "$W/$1/ArchiveRule.h"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if b "$W/$1" "$W/$1/t" 2>/dev/null && ! "$W/$1/t" > "$W/$1/log" && grep "^FAIL" "$W/$1/log" | grep -q "$3"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
mtf dots "s/if (n == 2 \&\& s\[0\] == '.' \&\& s\[1\] == '.') { out\[0\] = 0; return 0; }//" "never above"
mtf climb "s/if (named || ++up > depth) return 0;/++up;/" "lead out"
mtf gap 's/if (misses \&\& gone/if (0 \&\& gone/' "not there is named"
mtf docx 's/".zipx", /".zipx", ".docx", /' "no archive"
mtf kind 's/if (a.parts == MSBD_AP_NUMBER) len -= 4;//' "the word under Kind"
mtf comic 's/MSBDArchEnds(n, len, ".cbz") || //' "not unpacked"
# where Finder and the Dock's Downloads ask it: opened, only what is unpacked by a tap; Expand in Quick Look, whatever it is
A=../statusbar/FinderArchive.h; F=../statusbar/MSBDNativeWindowFinder.m
if grep -qF 'return !MSBDArchOpensElsewhere(path.lastPathComponent.UTF8String) && DMFinderArchiveOpen(path, w); }' $A && [ "$(grep -c 'DMFinderArchiveTap(it.alias ?\|DMFinderArchiveTap(path, DMFinderOps())' $F)" = 2 ] && ! grep -q 'DMFinderArchiveOpen(' $F \
   && grep -q '^- (void)dm_expand .*DMFinderArchiveOpen(_file' $A; then echo "PASS  a tap asks first, Expand does not"; else echo "FAIL  a tap asks first, Expand does not"; fails=1; fi
mtf id "s/if (!s || strlen(s) != 32) return 0;/if (!s) return 0;/" "32 digits"
[ $fails = 0 ] && echo "ALL PASS"; exit $fails
