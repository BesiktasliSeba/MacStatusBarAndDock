#!/bin/bash
# test-releasecalls.sh: every function of ours that a release build calls is in a release build too (698: one stood inside #if DEBUG, every debug build and every
# compile of single files was green, and a release build would not have linked). tools/test-releasecalls.py, then a tree of its own with the fault in it.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT; export PYTHONDONTWRITEBYTECODE=1
if python3 -I test-releasecalls.py "${TREE:-..}"; then echo "PASS  no function that only a debug build has is called by a release build"; else echo "FAIL  a release build would not link"; bad=1; fi
mkdir -p "$W/statusbar"
cat > "$W/statusbar/a.m" <<'EOM'
#if DEBUG
MSBD_INTERNAL int MSBDOnlyDebug(void) { return 1; }
MSBD_INTERNAL int MSBDBoth(void) { return 1; }
MSBD_INTERNAL int MSBDAskedInDebug(void) { return 1; }
#else
static inline int MSBDBoth(void) { return 0; }
#endif
MSBD_INTERNAL int MSBDAlways(void) { return 2; }
EOM
cat > "$W/statusbar/b.m" <<'EOM'
MSBD_INTERNAL int MSBDOnlyDebug(void);   // (a.m)
static void f(void) {
    int x = MSBDBoth() + MSBDAlways();
#ifdef DEBUG
    x += MSBDAskedInDebug();
#endif
    // MSBDAskedInDebug() in a comment, "MSBDAskedInDebug()" in words
}
EOM
python3 -I test-releasecalls.py "$W" > "$W/o" && echo "PASS  asked for in debug builds only, there in both, or named in a comment: nothing is said" || { echo "FAIL  a false alarm:"; cat "$W/o"; bad=1; }
echo 'static int g(void) { return MSBDOnlyDebug(); }' >> "$W/statusbar/b.m"
python3 -I test-releasecalls.py "$W" > "$W/o"; [ $? = 1 ] && grep -q 'b.m:9: MSBDOnlyDebug' "$W/o" && echo "PASS  made to fail: a release build calls it" || { echo "FAIL  not noticed: a release build calls it"; cat "$W/o"; bad=1; }
[ $bad = 0 ] && echo "PASS  test-releasecalls" || echo "FAIL  test-releasecalls"; exit $bad
