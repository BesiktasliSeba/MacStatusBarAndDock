#!/bin/bash
# Mac test of EthernetFix.x's demand-driven EthernetDetailFix bundle observer (1.8.9.3: zero repeating timers in Settings).
set -e
cd "$(dirname "$0")"
T=$(cd "${TREE:-..}" && pwd)
X="$T/macsettings/EthernetFix.x"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

cut_inc() {
  awk '/^static pthread_mutex_t gEthernetDetailLock/{p=1} p{print} p && /^%ctor \{/{exit}' "$1" \
    | grep -v '^%ctor' \
    | sed 's/%init(EthernetDetailFix);/gInitCount++;/' > "$2"
}

cut_inc "$X" "$W/eth.inc"
check "EthernetFix.x has EthernetInstallDetailFixIfLoaded section" "[ -s '$W/eth.inc' ]"
check "EthernetFix.x creates zero dispatch timers (no DISPATCH_SOURCE_TYPE_TIMER / ethernetPoll)" \
  "! grep -q 'DISPATCH_SOURCE_TYPE_TIMER\\|ethernetPoll' '$X'"
check "EthernetFix.x checks EthernetInstallDetailFixIfLoaded on row selection and NSBundleDidLoadNotification" \
  "grep -q 'EthernetInstallDetailFixIfLoaded();' '$X' && grep -q 'NSBundleDidLoadNotification' '$X'"

echo "== behaviour (-O2)"
xcrun clang -fobjc-arc -O2 -Wall -Werror -DETHERNET_INC="\"$W/eth.inc\"" -framework Foundation -o "$W/t" test-ethernetfix.m
"$W/t" || fails=1

echo "== behaviour (ASan + UBSan)"
xcrun clang -fobjc-arc -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Werror -DETHERNET_INC="\"$W/eth.inc\"" -framework Foundation -o "$W/t-asan" test-ethernetfix.m
ASAN_OPTIONS=detect_leaks=0 "$W/t-asan" >/dev/null || { echo "FAIL  ASan/UBSan run failed"; fails=1; }
echo "PASS  ASan + UBSan clean"

if [ -z "$TREE" ]; then
  echo "== made-to-fail copies"
  mtf() {
    local d="$W/mtf-$1"; mkdir -p "$d"
    perl -0pe "$2" "$X" > "$d/EthernetFix.x"
    if cmp -s "$X" "$d/EthernetFix.x"; then echo "FAIL  mtf $1: substitution did not apply"; fails=1; return; fi
    cut_inc "$d/EthernetFix.x" "$d/eth.inc"
    if xcrun clang -fobjc-arc -O2 -DETHERNET_INC="\"$d/eth.inc\"" -framework Foundation -o "$d/t" test-ethernetfix.m 2>/dev/null && "$d/t" >/dev/null 2>&1; then
      echo "FAIL  mtf $1: not caught"; fails=1
    else
      echo "PASS  mtf $1: caught"
    fi
  }
  mtf "class-check-dropped" 's/!objc_getClass\("AppleEthernetSettingsController"\)/0/'
  mtf "observer-left-alive" 's/if \(obs\) \[\[NSNotificationCenter defaultCenter\] removeObserver:obs\];/(void)obs;/'
  mtf "installed-guard-dropped" 's/if \(gEthernetDetailInstalled \|\|/if (0 ||/'
fi

[ $fails = 0 ] && echo "test-ethernetfix: all checks pass" || { echo "test-ethernetfix: FAILED"; exit 1; }
