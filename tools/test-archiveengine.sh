#!/bin/bash
# FEATURE: finder-native
# Mac test of msbdarchive's engine (archivehelper/Engine.c, Names.c, with the libarchive of third_party/): made-up hostile archives ("../", absolute
# paths, links out, bombs, lies about sizes, set-uid, cut and flipped bytes), names in old encodings, passwords, parts, making archives, libarchive's
# own small test archives, and noise (every fixture changed at random, in a process of its own, under the sanitizers where they are there).
# MSBD_FUZZ_SECONDS (25), MSBD_FUZZ_SEED (583); MSBD_ARCH_NOBREAK=1 leaves out the made-to-fail copies.
set -e
cd "$(dirname "$0")"
W=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$W"' EXIT
. ./archive-lib.sh
FLAGS=(-O1 -Wall -Wno-unused-function -Wno-misleading-indentation -DMSBD_ARCH_ASK_FROM="(16ULL << 20)" -DMSBD_ARCH_MANY=3000u -DMSBD_ARCH_SHOWN=2500u -DMSBD_ARCH_TEST_NAMES)
SAN=(); if echo 'int main(void){return 0;}' > "$W/s.c" && clang -fsanitize=address,undefined -o "$W/s" "$W/s.c" 2>/dev/null && "$W/s" 2>/dev/null; then SAN=(-fsanitize=address,undefined -fno-sanitize-recover=bounds,object-size,return,null); fi
archive_lib "$W/lib" -O1 -g1 ${SAN[@]+"${SAN[@]}"} || { echo "FAIL  libarchive does not build"; exit 1; }
make_test() {   # $1 the engine's folder, $2 the program (folder/../common must be there)
  clang "${FLAGS[@]}" -g1 ${SAN[@]+"${SAN[@]}"} "${ARCH_INC[@]}" -I"$1" -o "$2" "$3/tools/test-archiveengine.c" "$1/Engine.c" "$1/Names.c" "$W/lib/libla.a" "${ARCH_LIBS[@]}"
}
export ASAN_OPTIONS=detect_leaks=0:allocator_may_return_null=1:max_allocation_size_mb=1500 UBSAN_OPTIONS=print_stacktrace=0 TMPDIR="$W"
make_test "$ARCH_ROOT/archivehelper" "$W/t" "$ARCH_ROOT" || { echo "FAIL  the engine does not build"; exit 1; }
echo "      (sanitizers: ${SAN[*]:-none here})"
fails=0
"$W/t" all archive-fixtures 2> "$W/err" || fails=1
if grep -q "runtime error\|AddressSanitizer" "$W/err"; then echo "FAIL  the sanitizers complain:"; grep "runtime error\|AddressSanitizer" "$W/err" | sort | uniq -c | head; fails=1; fi
"$W/t" fuzz archive-fixtures "${MSBD_FUZZ_SECONDS:-25}" "${MSBD_FUZZ_SEED:-583}" 2> "$W/ferr" || fails=1
if grep -q "AddressSanitizer" "$W/ferr"; then echo "FAIL  noise: the sanitizer complains:"; grep "ERROR: AddressSanitizer\|SUMMARY" "$W/ferr" | sort | uniq -c | head; fails=1; fi
grep "archivehelper/.*runtime error" "$W/ferr" | sort | uniq -c | head -5
# made-to-fail copies: the engine with one guard switched off must fail its rows
mtf() {   # $1 name, $2 file, $3 the exact text, $4 what it becomes, $5 the row that must fail
  local c; c=$(mktemp -d "$W/c.XXXXXX"); mkdir -p "$c/tools" "$c/common" "$c/archivehelper"
  cp test-archiveengine.c "$c/tools/"; cp ../common/ArchiveRule.h "$c/common/"; cp ../archivehelper/*.[ch] "$c/archivehelper/"
  python3 -I - "$c/$2" "$3" "$4" <<'PY' || { echo "FAIL  made-to-fail ($1): its line is not there exactly once"; fails=1; return; }
import sys
p, a, b = sys.argv[1:]; s = open(p, encoding='utf-8').read()
if s.count(a) != 1: sys.exit(1)
open(p, 'w', encoding='utf-8').write(s.replace(a, b))
PY
  make_test "$c/archivehelper" "$c/t" "$c" 2> /dev/null || { echo "FAIL  made-to-fail ($1): does not build"; fails=1; return; }
  "$c/t" all archive-fixtures > "$c/log" 2>/dev/null || true
  if grep "^FAIL" "$c/log" | grep -q -- "$5"; then echo "PASS  made-to-fail: $1"; else echo "FAIL  made-to-fail ($1): not caught by \"$5\""; grep "^FAIL" "$c/log" | head -3; fails=1; fi
}
if [ -z "$MSBD_ARCH_NOBREAK" ] && command -v python3 >/dev/null; then
  { # (side by side, three at a time: each says its own line)
  E=archivehelper/Engine.c; R=common/ArchiveRule.h
  mtf "\"..\" let through" $R "if (n == 2 && s[0] == '.' && s[1] == '.') { out[0] = 0; return 0; }" "" 'nothing outside' &
  mtf "links not looked at" $E "int safe = shown ? MSBDArchSafeLink(path, shown) : 0;" "int safe = shown ? 1 : 0;" 'links: those that stay' &
  mtf "a link's \"..\" behind a name let through" $R "if (named || ++up > depth) return 0;" "if (++up > depth + 1) return 0;" 'links: those that stay' &
  wait
  mtf "the same name twice written into" $E "if (unlinkat(dir, leaf, 0) == 0) fd = openat(dir, leaf, O_WRONLY | O_CREAT | O_EXCL" "fd = openat(dir, leaf, O_WRONLY | O_CREAT | O_TRUNC" 'hard links: inside only' &
  mtf "set-uid kept" $E "mode = archive_entry_perm(e) & 0755;" "mode = archive_entry_perm(e);" 'no set-uid' &
  mtf "a failed one not cleared away" $E "if (r->code != MSBD_ARCH_OK) MAClear(job->stage);" "" 'refused, nothing left' &
  wait
  mtf "no question on the way" $E "if (!u->allowBig && MSBDArchSuspicious(u->packed, least)) {" "if (0) {" 'asked on the way' &
  mtf "no look at the room on the way" $E "if (more <= room && room - more >= u->job->room + (32u << 20)) return 1;" "return 1;" 'no room' &
  mtf "no look at the room while one is made" $E "if (!(u->r->items & 1023) && !Room(u, 0)) return 0;" "" 'no room for a new archive' &
  mtf "iCloud's stand-ins packed as the files" $E "if (MSBDArchCloudStub(x->fts_path, x->fts_name))" "if (0)" 'a folder with a file that is only in iCloud' &
  wait
  mtf "a checksum that does not match passed over" $E "if (rc != ARCHIVE_OK) {" "if (rc < ARCHIVE_FAILED) {" 'one flipped bit' &
  wait
  mtf "a missing part not named" $E 'if (u->partCount && gone[0]) { Say(u->r, MSBD_ARCH_PART, "%s", gone); return 0; }' "" 'the second is not there' &
  mtf "names taken for Latin letters" $E "return MANameDecoded(raw, u->enc);" "return MANameDecoded(raw, -1);" 'names: Turkish' &
  mtf "an archive written over" $E 'openat(dir, leaf, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0644);' 'openat(dir, leaf, O_WRONLY | O_CREAT | O_TRUNC, 0644);' 'never made through a link' &
  wait
  mtf "a hole that costs nothing" $E "if (!Room(u, to - from) || !Grow(u, o, to - from)) return 0;" "" 'a hole of 100 MB' &
  mtf "folders left open while it clears away" $E "MAClear(sub); close(sub);" "MAClear(sub);" 'no folder left open' &
  mtf "empty items that cost nothing" $E "(uint64_t)o->made * MSBD_ARCH_ITEM, takes;" "0, takes;" '6000 empty folders' &
  wait
  mtf "the password asked for without an end" $E "&& !u->proved && !u->slipped++" "" 'its second item damaged' &
  mtf "unpacked over what a wrong password left" $E "if (MAClear(job->stage) == 0) continue;" "MAClear(job->stage); continue;" "can't be cleared away" &
  mtf "a link to the top not said" $E "if (safe == 2) u->r->top = 1;" "" 'a link to what stands beside' &
  wait
  mtf "a part that is a link taken" $E 'u->dir, name) < (int)sizeof p && fstatat(AT_FDCWD, p, &st, AT_SYMLINK_NOFOLLOW_ANY)' 'u->dir, name) < (int)sizeof p && stat(p, &st)' 'a part that is a link' &
  mtf "a link taken for the file it leads to" $E 'if (fstatat(AT_FDCWD, p, &st, AT_SYMLINK_NOFOLLOW_ANY) != 0) {' 'if (stat(p, &st) != 0) {' 'a link named link.txt.gz' &
  mtf "the encoding guessed at every name" $E '(!(u->rawCount & (u->rawCount - 1)) || u->rawCount == NAMES_MOST)' '1' 'names: 600 in an old encoding' &
  wait
  mtf "a pipe waited for" $E 'PackOpen(f->fts_accpath, O_NONBLOCK)' 'PackOpen(f->fts_accpath, 0)' 'files that become pipes' &
  mtf "a file packed through a link on the way" $E 'PackOpen(f->fts_accpath, O_NONBLOCK)' 'open(f->fts_accpath, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)' 'a file in it' &
  mtf "a link's words read through a link on the way" $E 'PackLink(f->fts_accpath, target, sizeof target - 1)' 'readlink(f->fts_accpath, target, sizeof target - 1)' 'a link in it' &
  wait
  mtf "a folder packed that is a link by now" $E 'int d = PackOpen(f->fts_accpath, O_DIRECTORY); if (d < 0)' 'int d = PackOpen("/", O_DIRECTORY); if (d < 0)' 'only names behind the link' &
  mkdir -p "$W/lib2"; cp "$W"/lib/*.o "$W/lib2/"; sed 's/ | O_NOFOLLOW_ANY | O_NONBLOCK);/);/' "$ARCH_ROOT/third_party/libarchive/archive_read_open_filename.c" > "$W/lib2/open.c"
  clang -w -O1 ${SAN[@]+"${SAN[@]}"} "${ARCH_INC[@]}" -c -o "$W/lib2/archive_read_open_filename.o" "$W/lib2/open.c" && clang "${FLAGS[@]}" ${SAN[@]+"${SAN[@]}"} "${ARCH_INC[@]}" -o "$W/lib2/t" test-archiveengine.c ../archivehelper/Engine.c ../archivehelper/Names.c "$W"/lib2/archive_*.o "${ARCH_LIBS[@]}" 2>/dev/null
  "$W/lib2/t" all archive-fixtures > "$W/lib2/log" 2>/dev/null || true
  if grep '^FAIL' "$W/lib2/log" | grep -q 'the open itself' || [ ! -s "$W/lib2/log" ] || ! grep -q 'rows, ' "$W/lib2/log"; then [ -s "$W/lib2/log" ] && echo "PASS  made-to-fail: an open that follows links" || echo "FAIL  made-to-fail (an open that follows links): did not run"; else echo "FAIL  made-to-fail (an open that follows links): not caught"; fi
  wait
  } > "$W/mtf" 2>&1; cat "$W/mtf"; ! grep -q '^FAIL' "$W/mtf" && [ "$(grep -c '^PASS' "$W/mtf")" = 28 ] || fails=1
fi
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
