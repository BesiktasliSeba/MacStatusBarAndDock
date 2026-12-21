#!/bin/bash
# Mac test of the links into our Settings pages where iPadOS 18's Settings has them, and of the way our pages are opened as Open Apps as Windows
# says (common/SettingsRoot.h, test-settingslink.m; 1.6.0).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -o "$W/tsl" test-settingslink.m
"$W/tsl"
SAN_FLAGS="-fsanitize=undefined -fno-sanitize-recover=undefined"
if printf 'int main(void){return 0;}\n' | clang -x c - -O1 -fsanitize=address,undefined -o "$W/san_probe" >/dev/null 2>&1 && "$W/san_probe" >/dev/null 2>&1; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize-recover=undefined"
fi
clang -O1 -g $SAN_FLAGS -fno-omit-frame-pointer -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -o "$W/tsl-san" test-settingslink.m
"$W/tsl-san" >/dev/null
