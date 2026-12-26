# archive-lib.sh -- (sourced) libarchive's parts as msbdarchive has them, built for a Mac test: archive_lib <out folder> <extra flags...> makes libla.a there.
ARCH_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCH_INC=(-I"$ARCH_ROOT/archivehelper" -I"$ARCH_ROOT/third_party/libarchive" -I"$ARCH_ROOT/third_party/liblzma" '-DPLATFORM_CONFIG_H="msbd_la_config.h"')
[ "$(uname -r | cut -d. -f1)" -ge 21 ] || ARCH_INC+=(-include "$ARCH_ROOT/tools/archive-oldkernel.h")   # (before macOS 12: its first lines say why)
ARCH_LIBS=(-lz -lbz2 -llzma -liconv -framework CoreFoundation)
archive_lib() {
  local out="$1"; shift; mkdir -p "$out"
  ls "$ARCH_ROOT"/third_party/libarchive/*.c | xargs -n 6 -P "${MSBD_TEST_JOBS:-4}" bash -c 'out="$1"; shift; n=$1; shift; fl=(); for ((i=0;i<n;i++)); do fl+=("$1"); shift; done; for f in "$@"; do clang -w -c "${fl[@]}" -o "$out/$(basename "$f" .c).o" "$f" || exit 255; done' _ "$out" $((${#ARCH_INC[@]} + $#)) "${ARCH_INC[@]}" "$@" || return 1
  ar -rcs "$out/libla.a" "$out"/*.o 2>/dev/null
}
