#!/bin/bash
# FEATURE: finder-native
# test-linkat.sh: links read and made in a held folder without the two calls iPadOS 15 refuses SpringBoard (common/LinkAt.h), and the trigger that tries every
# new call once (common/CallsTry.h). Then copies with one fault each: every one must be caught.
cd "$(dirname "$0")" || exit 1
W=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "${W:?}"' EXIT; fails=0; n=0
one() {   # NAME: $W/NAME/common built with the test and run
  [ -z "$DISK" ] || { rm -rf "${DISK:?}"; mkdir "$DISK"; }
  mkdir -p "$W/$1/tools" "$W/$1/run"; cp test-linkat.m "$W/$1/tools/"
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -O1 -framework Foundation -o "$W/$1/t" "$W/$1/tools/test-linkat.m" 2> "$W/$1/cc" || { echo "FAIL  $1 does not build"; head -5 "$W/$1/cc"; return 2; }
  perl -e 'alarm 60; exec @ARGV' "$W/$1/t" "$W/$1/run" $DISK > "$W/$1/out" 2>&1
}
# (another disk: a small image; without hdiutil its rows are left out)
DISK=; mkdir "$W/disk"; if command -v hdiutil > /dev/null && hdiutil create -quiet -size 8m -fs HFS+ -volname msbdlink "$W/d.dmg" 2> /dev/null && hdiutil attach -quiet -nobrowse -mountpoint "$W/disk" "$W/d.dmg" 2> /dev/null; then
  DISK="$W/disk/here"; trap 'hdiutil detach -quiet -force "$W/disk" 2> /dev/null; rm -rf "${W:?}"' EXIT; mkdir "$DISK"
fi
mkdir "$W/real"; cp -R ../common "$W/real/common"; one real || fails=1; cat "$W/real/out"
broken() {   # NAME FROM TO, a word of its row
  mkdir "$W/$1"; cp -R ../common "$W/$1/common"; n=$((n + 1)); FROM="$2" TO="$3" perl -0777 -pi -e 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' "$W/$1/common/LinkAt.h"
  cmp -s ../common/LinkAt.h "$W/$1/common/LinkAt.h" && { echo "FAIL  altered copy $1: nothing changed"; fails=1; return; }
  one "$1"; [ $? = 2 ] && { fails=1; return; }
  if grep '^FAIL' "$W/$1/out" | grep -q "$4"; then echo "PASS  altered copy $1: caught"; else echo "FAIL  altered copy $1: not caught"; fails=1; fi
}
broken taken 'if (lstat(a, &now) != 0 || now.st_dev != own.st_dev || now.st_ino != own.st_ino || fcntl(fd, F_GETPATH, b) != 0 || strcmp(a, b) || (off_t)n != own.st_size)' 'if (0 && lstat(a, &now) != 0 && b[0])' 'swapped for a link in the middle'
broken over 'name, up, leaf, RENAME_EXCL)' 'name, up, leaf, 0)' 'name that is taken'
broken besideover '"link", up, leaf, RENAME_EXCL)' '"link", up, leaf, 0)' 'its name taken'
broken elsewhere 'now.st_ino != own.st_ino) unlink(at);' 'now.st_ino != own.st_ino) (void)0;' 'landed elsewhere'
broken unseen 'if (n < 0 || (size_t)n != strlen(target) || memcmp(is, target, (size_t)n)) {' 'if (0 && n) {' 'in the middle: none'
broken folder 'close(in); unlinkat(up, dir, AT_REMOVEDIR);' 'close(in);' 'only it'
[ -z "$DISK" ] || broken onedisk 'if (k == EXDEV) return MSBDLinkMakeBeside(target, up, leaf);' '' 'on another disk'
broken left 'if (k) unlinkat(in, name, 0);' '' 'nothing is left in our own'
broken lead 'O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) :' 'O_RDONLY | O_DIRECTORY | O_CLOEXEC) :' 'our own folder is a link'
broken follows 'O_RDONLY | O_SYMLINK | O_NONBLOCK | O_CLOEXEC' 'O_RDONLY | O_NONBLOCK | O_CLOEXEC' 'the second way: the same'
[ $fails = 0 ] && echo "test-linkat: all checks pass, $n altered copies caught" || { echo "test-linkat: FAILED"; exit 1; }
