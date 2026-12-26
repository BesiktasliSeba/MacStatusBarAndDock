#!/bin/bash
# FEATURE: finder-native
# test-handinto.sh: a file handed to an app (Open With, a drag into its window, Share) is put into the app's own folder and nowhere else, whatever links the
# app has put on the way, and the clean-up takes nothing away outside it (common/HandInto.h). Then copies with one fault each: every one must be caught.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; fails=0; n=0
one() {   # NAME: common/HandInto.h of $W/NAME built with the test and run
  mkdir -p "$W/$1/tools" "$W/$1/run"; cp test-handinto.c "$W/$1/tools/"
  clang -Wall -Werror -Wno-unused-function -O1 -o "$W/$1/t" "$W/$1/tools/test-handinto.c" 2> "$W/$1/cc" || { echo "FAIL  $1 does not build"; head -5 "$W/$1/cc"; return 2; }
  perl -e 'alarm 30; exec @ARGV' "$W/$1/t" "$W/$1/run" > "$W/$1/out" 2>&1
}
mkdir -p "$W/real/common"; cp ../common/HandInto.h "$W/real/common/"; one real || fails=1; cat "$W/real/out"
broken() {   # NAME FROM TO
  mkdir -p "$W/$1/common"; n=$((n + 1)); FROM="$2" TO="$3" perl -0777 -pe 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' ../common/HandInto.h > "$W/$1/common/HandInto.h"
  cmp -s ../common/HandInto.h "$W/$1/common/HandInto.h" && { echo "FAIL  altered copy $1: nothing changed"; fails=1; return; }
  one "$1"; case $? in 0) echo "FAIL  altered copy $1: not caught"; fails=1;; 2) fails=1;; *) echo "PASS  altered copy $1: caught";; esac
}
broken wayfollows 'const int how = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;' 'const int how = O_RDONLY | O_DIRECTORY | O_CLOEXEC;'
broken rootlink 'open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)' 'open(root, O_RDONLY | O_DIRECTORY | O_CLOEXEC)'
broken dots 'if (strcmp(one, ".") && strcmp(one, "..")) {' 'if (1) {'
broken otherfile 'O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK' 'O_RDONLY | O_NONBLOCK'
broken waits 'O_NOFOLLOW_ANY | O_NONBLOCK' 'O_NOFOLLOW_ANY'
broken over 'O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC' 'O_WRONLY | O_CREAT | O_CLOEXEC'
broken unread 'fchmodat(folder, name, 0644, AT_SYMLINK_NOFOLLOW);' ''
broken clearlink 'if (!S_ISDIR(st.st_mode)) return unlinkat(folder, name, 0) == 0 ? 0 : errno;
    int fd = level < 16 ? openat(folder, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)' 'int fd = level < 16 ? openat(folder, name, O_RDONLY | O_DIRECTORY | O_CLOEXEC)'
broken noend 'level < 16 ?' '1 ?'
broken folderlink ' || !S_ISDIR(st.st_mode))) {' ')) {'
broken folderway 'open(p, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)' 'open(p, O_RDONLY | O_DIRECTORY | O_CLOEXEC)'
broken folderfollow 'into, leaf, CLONE_NOFOLLOW)' 'into, leaf, 0)'
broken filefollow 'fclonefileat(file, folder, name, CLONE_NOFOLLOW)' 'fclonefileat(file, folder, name, 0)'
[ ! -L /etc ] || [ ! -r /etc/hosts ] || broken etcway ' || !strncmp(real, "/etc/", 5)' ''
# where it is used: nothing is handed over, or cleared, by a path of its own any more
F=../statusbar/MSBDNativeWindowFinder.m; X=../statusbar/Ext15Desktop.m
say() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fnof() { awk -v h="$2" '!f && index($0, h) == 1 { f = 1 } f { print } f && /^}/ { exit }' "$1"; }
for u in "$F|static NSDictionary *DMFDStageItem(" "$F|static void DMFDHandOver(" "$F|static void DMFDCleanLater(" "$F|static void DMFinderOpenWithHandTo(" "$F|static void DMFinderOpenWith(NSString *path, NSString *bundle" "$X|static BOOL XFDStage("; do
  B=$(fnof "${u%%|*}" "${u#*|}" | grep -v "zdir\|toURL:\[NSURL fileURLWithPath:zip\]\|removeItemAtPath:zip.stringBy")
  say "${u#*|}...: through HandInto.h alone" "[ -n \"\$B\" ] && grep -qE 'MSBDHand|MSBDWayInto' <<< \"\$B\" && ! grep -qE 'clonefile\\(|copyItem|createDirectory|removeItem|[^f]chmod\\(|writeToFile' <<< \"\$B\""
done
say "the sweep at the next start too" "fnof $F 'static void DMFDSweep(void) {' | grep -q 'MSBDHandClear(tmp, \"msb-drop\", 0)' && ! fnof $F 'static void DMFDSweep(void) {' | grep -q 'removeItemAtPath:\\[tmp '"
say "a folder is zipped from our own copy, in a window and on a TV" "[ \"\$(fnof $F 'static NSDictionary *DMFDStageItem(' | grep -c 'fileURLWithPath:from\] options:NSFileCoordinatorReadingForUploading\|DMFinderIPAWrite(from, ')\" = 2 ] && fnof $X 'static BOOL XFileDragBegin(' | grep -q 'fileURLWithPath:from\] options:NSFileCoordinatorReadingForUploading'"
say "an alias is asked about, or refused, at every start of a hand-over" "fnof $F 'static void DMFinderOpenWith(NSString *path, NSString *bundle' | grep -q 'if (DMFinderIsLink(path)) { DMFinderAskOriginal(' && fnof $F 'static void DMFinderShareTo(' | grep -q 'if (DMFinderIsLink(it.path)) {' && fnof $F 'static NSDictionary *DMFDStageItem(' | grep -q 'if (DMFinderIsLink(src)) {' && fnof $F 'static void DMFDHandOver(' | grep -q 'DMFinderAskOriginal(path, bundle, @.Hand Over Original' && fnof $X 'static BOOL XFileDragBegin(' | grep -q 'options:NSCaseInsensitiveSearch\] != NSOrderedSame) {.*return NO; }'"
[ $fails = 0 ] && echo "test-handinto: all checks pass, $n altered copies caught" || { echo "test-handinto: FAILED"; exit 1; }
